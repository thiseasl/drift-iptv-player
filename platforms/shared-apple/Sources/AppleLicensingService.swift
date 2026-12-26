import Combine
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import Security
import SwiftUI

@MainActor
final class AppleLicensingService: ObservableObject {
    @Published private(set) var deviceCode = DriftUILanguage.text("licensingUnregistered")
    @Published private(set) var appMAC = ""
    @Published private(set) var status = DriftUILanguage.text("licensingConnect")
    @Published private(set) var activationURL: URL?
    @Published private(set) var qrImage: CGImage?
    @Published private(set) var isBusy = false
    @Published private(set) var entitlementActive: Bool? = AppleLicensingService.storedEntitlementActive()
    @Published private(set) var entitlementExpiresAt: Date? = AppleLicensingService.storedEntitlementExpiry()

    private let platform: String
    private let baseURL = (Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_URL") as? String ?? "")
        .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    private let anonKey = Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_ANON_KEY") as? String ?? ""
    private var databaseDeviceID: String?

    init(platform: String) {
        self.platform = platform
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
        if let saved = AppleLicensingKeychain.load(DriftDeviceIdentity.keychainAccount),
           DriftDeviceIdentity.isMACAddress(saved) {
            appMAC = saved
            return
        }
        if deviceCode.hasPrefix("DRFT-") {
            let mac = DriftDeviceIdentity.macAddress(from: deviceCode)
            _ = AppleLicensingKeychain.save(mac, account: DriftDeviceIdentity.keychainAccount)
            appMAC = mac
            return
        }
        let installationID = AppleLicensingKeychain.load("drift-installation-id")
            ?? UUID().uuidString.lowercased()
        if AppleLicensingKeychain.load("drift-installation-id") == nil {
            _ = AppleLicensingKeychain.save(installationID, account: "drift-installation-id")
        }
        let mac = DriftDeviceIdentity.macAddress(from: installationID)
        _ = AppleLicensingKeychain.save(mac, account: DriftDeviceIdentity.keychainAccount)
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
            let installationID = AppleLicensingKeychain.load("drift-installation-id")
                ?? UUID().uuidString.lowercased()
            if AppleLicensingKeychain.load("drift-installation-id") == nil {
                guard AppleLicensingKeychain.save(installationID, account: "drift-installation-id") else {
                    throw AppleLicensingError.secureStorageUnavailable
                }
            }
            let response = try await post(
                "device-register",
                body: [
                    "installationId": installationID,
                    "platform": platform,
                    "deviceName": "DRIFT " + platform
                ],
                accessToken: session
            )
            guard let device = response["device"] as? [String: Any],
                  let id = device["id"] as? String,
                  let code = device["deviceId"] as? String else {
                throw AppleLicensingError.invalidResponse
            }
            databaseDeviceID = id
            deviceCode = code
            persistAppMAC()
            status = try await entitlementStatus(session: session, deviceID: id)
        } catch {
            persistAppMAC()
            if DriftDeviceIdentity.isMACAddress(appMAC) {
                _ = AppleLicensingKeychain.save(appMAC, account: DriftDeviceIdentity.keychainAccount)
            }
            status = error.localizedDescription
        }
    }

    func createActivationLink() async {
        if databaseDeviceID == nil {
            await register()
        }
        guard let databaseDeviceID else { return }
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
                throw AppleLicensingError.invalidResponse
            }
            activationURL = url
            qrImage = Self.makeQRCode(from: url.absoluteString)
            status = DriftUILanguage.text("licensingScanQr")
        } catch {
            status = error.localizedDescription
        }
    }

    func refreshEntitlement() async {
        if databaseDeviceID == nil {
            await register()
        }
        guard let databaseDeviceID else { return }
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
            throw AppleLicensingError.invalidResponse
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
        if let saved = AppleLicensingKeychain.load("drift-auth-session") {
            guard let data = saved.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let refreshToken = object["refresh_token"] as? String,
                  !refreshToken.isEmpty else {
                throw AppleLicensingError.savedSessionUnreadable
            }
            // A failed refresh must not create a replacement anonymous identity.
            // The paid licence is bound to the existing device account.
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
            throw AppleLicensingError.invalidResponse
        }
        let data = try JSONSerialization.data(withJSONObject: session)
        guard AppleLicensingKeychain.save(
            String(decoding: data, as: UTF8.self),
            account: "drift-auth-session"
        ) else {
            throw AppleLicensingError.secureStorageUnavailable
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
        let prefix = isAuthRoute ? "" : "functions/v1/"
        guard let url = URL(string: "\(baseURL)/\(prefix)\(route)") else {
            throw AppleLicensingError.invalidConfiguration
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AppleLicensingError.invalidResponse
        }
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(http.statusCode) else {
            let message = object["message"] as? String
                ?? object["msg"] as? String
                ?? object["error"] as? String
                ?? "DRIFT service unavailable (HTTP \(http.statusCode))."
            throw AppleLicensingError.server(message)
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

private enum AppleLicensingKeychain {
    private static let service = Bundle.main.bundleIdentifier ?? "com.drift.iptvplayer.apple"

    static func load(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ value: String, account: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        let identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [kSecValueData as String: data]
        let update = SecItemUpdate(identity as CFDictionary, attributes as CFDictionary)
        if update == errSecSuccess { return true }
        guard update == errSecItemNotFound else { return false }
        var item = identity
        item[kSecValueData as String] = data
        #if os(iOS) || os(tvOS)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        #endif
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}

private enum AppleLicensingError: LocalizedError {
    case invalidResponse
    case invalidConfiguration
    case secureStorageUnavailable
    case savedSessionUnreadable
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return DriftUILanguage.text("licensingInvalidResponse")
        case .invalidConfiguration:
            return DriftUILanguage.text("licensingInvalidUrl")
        case .secureStorageUnavailable:
            return DriftUILanguage.text("licensingSecureFailed")
        case .savedSessionUnreadable:
            return "The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence."
        case .server(let message):
            return message
        }
    }
}

struct ApplePremiumActivationView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var licensing: AppleLicensingService

    init(platform: String) {
        _licensing = StateObject(wrappedValue: AppleLicensingService(platform: platform))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Text(DriftUILanguage.text("premiumTitle")).font(.largeTitle.bold())
                    Text(DriftUILanguage.text("deviceId")).font(.headline)
                    Text(licensing.deviceCode)
                        .font(.system(.title2, design: .monospaced).bold())
                        #if !os(tvOS)
                        .textSelection(.enabled)
                        #endif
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
                    if let image = licensing.qrImage {
                        Image(decorative: image, scale: 1)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 260, height: 260)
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
                        Link(DriftUILanguage.text("openActivation"), destination: url)
                    }
                    Text(DriftUILanguage.text("boundLicence"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .navigationTitle(DriftUILanguage.text("deviceActivation"))
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button(DriftUILanguage.text("done")) { dismiss() }
                }
            }
            .task { await licensing.register() }
        }
    }
}
