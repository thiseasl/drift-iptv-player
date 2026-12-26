import Combine
import CoreImage
import CoreImage.CIFilterBuiltins
import DriftShared
import Foundation
import SwiftUI
import UIKit

@MainActor
final class IOSLicensingService: ObservableObject {
    private static let licensingSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }()

    @Published private(set) var deviceCode = DriftUILanguage.text("licensingUnregistered")
    @Published private(set) var appMAC = ""
    @Published private(set) var status = DriftUILanguage.text("licensingConnect")
    @Published private(set) var activationURL: URL?
    @Published private(set) var qrImage: CGImage?
    @Published private(set) var isBusy = false
    @Published private(set) var entitlementActive: Bool? = IOSLicensingService.storedEntitlementActive()
    @Published private(set) var entitlementExpiresAt: Date? = IOSLicensingService.storedEntitlementExpiry()

    private struct Device: Decodable {
        let id: String
        let deviceId: String
    }

    private var databaseDeviceID: String?
    private let baseURL = (Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_URL") as? String ?? "")
        .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    private let anonKey = Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_ANON_KEY") as? String ?? ""

    init() {
        persistAppMAC()
    }

    var isConfigured: Bool {
        baseURL.hasPrefix("https://") &&
            !baseURL.contains("YOUR_PROJECT_REF") &&
            !anonKey.isEmpty
    }

    var playbackAllowed: Bool {
        DriftEntitlementGate.playbackAllowed(
            licensingConfigured: isConfigured,
            active: entitlementActive,
            expiresAt: entitlementExpiresAt
        )
    }

    func persistAppMAC() {
        if let saved = KeychainStore.load(account: DriftDeviceIdentity.keychainAccount),
           DriftDeviceIdentity.isMACAddress(saved) {
            appMAC = saved
            return
        }
        if deviceCode.hasPrefix("DRFT-") {
            let mac = DriftDeviceIdentity.macAddress(from: deviceCode)
            _ = KeychainStore.save(mac, account: DriftDeviceIdentity.keychainAccount)
            appMAC = mac
            return
        }
        let installationID = KeychainStore.load(account: "drift-installation-id")
            ?? UUID().uuidString.lowercased()
        if KeychainStore.load(account: "drift-installation-id") == nil {
            _ = KeychainStore.save(installationID, account: "drift-installation-id")
        }
        let mac = DriftDeviceIdentity.macAddress(from: installationID)
        _ = KeychainStore.save(mac, account: DriftDeviceIdentity.keychainAccount)
        appMAC = mac
    }

    func register() async {
        persistAppMAC()
        guard isConfigured else {
            status = DriftUILanguage.text("licensingUnconfigured")
            persistAppMAC()
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let session = try await authSession()
            let installationID = KeychainStore.load(account: "drift-installation-id")
                ?? UUID().uuidString.lowercased()
            if KeychainStore.load(account: "drift-installation-id") == nil {
                guard KeychainStore.save(installationID, account: "drift-installation-id") else {
                    throw LicensingError.secureStorageUnavailable
                }
            }
            let platform = UIDevice.current.userInterfaceIdiom == .pad ? "ipados" : "ios"
            let response = try await post(
                "device-register",
                body: [
                    "installationId": installationID,
                    "platform": platform,
                    "deviceName": UIDevice.current.name
                ],
                accessToken: session
            )
            guard let device = response["device"] as? [String: Any],
                  let id = device["id"] as? String,
                  let code = device["deviceId"] as? String else {
                throw LicensingError.invalidResponse
            }
            databaseDeviceID = id
            deviceCode = code
            persistAppMAC()
            status = try await entitlementStatus(session: session, deviceID: id)
        } catch {
            persistAppMAC()
            if DriftDeviceIdentity.isMACAddress(appMAC) {
                _ = KeychainStore.save(appMAC, account: DriftDeviceIdentity.keychainAccount)
            }
            status = error.localizedDescription
        }
    }

    func createActivationLink() async {
        guard let databaseDeviceID else {
            await register()
            guard self.databaseDeviceID != nil else { return }
            await createActivationLink()
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let session = try await authSession()
            let response = try await post(
                "pairing-create",
                body: ["deviceId": databaseDeviceID],
                accessToken: session
            )
            guard let rawURL = response["activationUrl"] as? String,
                  let url = URL(string: rawURL),
                  url.scheme == "https" else {
                throw LicensingError.invalidResponse
            }
            activationURL = url
            qrImage = Self.makeQRCode(from: url.absoluteString)
            status = DriftUILanguage.text("licensingScanQr")
        } catch {
            status = error.localizedDescription
        }
    }

    func refreshEntitlement() async {
        guard let databaseDeviceID else {
            await register()
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let session = try await authSession()
            status = try await entitlementStatus(session: session, deviceID: databaseDeviceID)
        } catch {
            status = error.localizedDescription
        }
    }

    private func entitlementStatus(session: String, deviceID: String) async throws -> String {
        let response = try await post(
            "entitlement-snapshot",
            body: ["deviceId": deviceID],
            accessToken: session
        )
        guard let entitlement = response["entitlement"] as? [String: Any] else {
            throw LicensingError.invalidResponse
        }
        persistEntitlement(entitlement)
        if entitlement["active"] as? Bool == true,
           entitlement["type"] as? String == "FREE_TRIAL" {
            return DriftUILanguage.text("trialActive")
        }
        if entitlement["active"] as? Bool == true {
            return DriftUILanguage.format("premiumActive", entitlement["type"] as? String ?? "Premium")
        }
        return DriftUILanguage.text("freeTier")
    }

    private func persistEntitlement(_ entitlement: [String: Any]) {
        let active = entitlement["active"] as? Bool ?? false
        entitlementActive = active
        UserDefaults.standard.set(active, forKey: "drift.entitlement.active")
        if let raw = entitlement["expiresAt"] as? String, let date = DriftEntitlementGate.parseExpiry(raw) {
            entitlementExpiresAt = date
            UserDefaults.standard.set(raw, forKey: "drift.entitlement.expiresAt")
        } else {
            entitlementExpiresAt = nil
            UserDefaults.standard.removeObject(forKey: "drift.entitlement.expiresAt")
        }
    }

    private static func storedEntitlementActive() -> Bool? {
        guard UserDefaults.standard.object(forKey: "drift.entitlement.active") != nil else { return nil }
        return UserDefaults.standard.bool(forKey: "drift.entitlement.active")
    }

    private static func storedEntitlementExpiry() -> Date? {
        DriftEntitlementGate.parseExpiry(UserDefaults.standard.string(forKey: "drift.entitlement.expiresAt"))
    }

    private func authSession() async throws -> String {
        let stored: String?
        do {
            stored = try KeychainStore.loadResult(account: "drift-auth-session")
        } catch {
            throw LicensingError.secureStorageUnavailable
        }
        if let stored {
            guard let data = stored.data(using: .utf8),
                  let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let refreshToken = saved["refresh_token"] as? String,
                  !refreshToken.isEmpty else {
                throw LicensingError.savedSessionUnreadable
            }
            // A failed refresh must not create a replacement anonymous identity.
            let refreshed = try await post(
                "/auth/v1/token?grant_type=refresh_token",
                body: ["refresh_token": refreshToken],
                isAuthRoute: true
            )
            return try persistSession(refreshed)
        }
        let created = try await post(
            "/auth/v1/signup",
            body: ["data": ["app": "DRIFT"]],
            isAuthRoute: true
        )
        return try persistSession(created)
    }

    private func persistSession(_ session: [String: Any]) throws -> String {
        guard let accessToken = session["access_token"] as? String,
              let refreshToken = session["refresh_token"] as? String,
              !accessToken.isEmpty, !refreshToken.isEmpty else {
            throw LicensingError.invalidResponse
        }
        let data = try JSONSerialization.data(withJSONObject: session)
        guard KeychainStore.save(String(decoding: data, as: UTF8.self), account: "drift-auth-session") else {
            throw LicensingError.secureStorageUnavailable
        }
        return accessToken
    }

    private func post(
        _ path: String,
        body: [String: Any],
        accessToken: String? = nil,
        isAuthRoute: Bool = false
    ) async throws -> [String: Any] {
        let route = path.hasPrefix("/") ? String(path.dropFirst()) : path
        let url = URL(string: "\(baseURL)/\(isAuthRoute ? "" : "functions/v1/")\(route)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await Self.licensingSession.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LicensingError.invalidResponse
        }
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(http.statusCode) else {
            let message = object["message"] as? String
                ?? object["msg"] as? String
                ?? object["error"] as? String
                ?? "DRIFT service unavailable (HTTP \(http.statusCode))."
            throw LicensingError.server(message)
        }
        return object
    }

    private static func makeQRCode(from value: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else {
            return nil
        }
        return CIContext().createCGImage(output, from: output.extent)
    }
}

private enum LicensingError: LocalizedError {
    case invalidResponse
    case secureStorageUnavailable
    case savedSessionUnreadable
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return DriftUILanguage.text("licensingInvalidResponse")
        case .secureStorageUnavailable:
            return DriftUILanguage.text("licensingSecureUnlock")
        case .savedSessionUnreadable:
            return DriftUILanguage.text("licensingSessionUnreadable")
        case .server(let message):
            return message
        }
    }
}

struct IOSPremiumActivationView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var licensing = IOSLicensingService()
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Text(DriftUILanguage.text("premiumTitle"))
                        .font(.largeTitle.bold())
                    Text(DriftUILanguage.text("deviceId"))
                        .font(.headline)
                    Text(licensing.deviceCode)
                        .font(.system(.title2, design: .monospaced).bold())
                        .textSelection(.enabled)
                        .accessibilityIdentifier("premium.device-id")
                    Text("MAC: \(licensing.appMAC)")
                        .font(.headline)
                    Text(DriftDeviceIdentity.hardwareUnavailableDetail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Text(DriftUILanguage.text("generatedId"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Text(DriftUILanguage.text("premiumBody"))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button(DriftUILanguage.text("copyDeviceId")) {
                        UIPasteboard.general.string = licensing.deviceCode
                        copied = true
                    }
                    .disabled(!licensing.deviceCode.hasPrefix("DRFT-"))
                    if let image = licensing.qrImage {
                        Image(uiImage: UIImage(cgImage: image))
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 240, height: 240)
                            .padding(12)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    Text(licensing.status)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                    Button(licensing.isBusy ? DriftUILanguage.text("pleaseWait") : DriftUILanguage.text("showQr")) {
                        Task { await licensing.createActivationLink() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(licensing.isBusy || !licensing.isConfigured)
                    Button(DriftUILanguage.text("refreshLicence")) {
                        Task { await licensing.refreshEntitlement() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(licensing.isBusy || !licensing.isConfigured)
                    if let url = licensing.activationURL {
                        ShareLink(item: url) {
                            Label(DriftUILanguage.text("shareActivation"), systemImage: "square.and.arrow.up")
                        }
                    }
                    Text(DriftUILanguage.text("boundLicence"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .navigationTitle(DriftUILanguage.text("deviceActivation"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(DriftUILanguage.text("done")) { dismiss() }
                }
            }
            .task { await licensing.register() }
            .alert(DriftUILanguage.text("copied"), isPresented: $copied) {
                Button(DriftUILanguage.text("ok"), role: .cancel) { }
            } message: {
                Text(DriftUILanguage.text("deviceIdCopied"))
            }
        }
    }
}
