import Combine
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import Security
import SwiftUI

@MainActor
final class AppleLicensingService: ObservableObject {
    @Published private(set) var deviceCode = "Not registered"
    @Published private(set) var status = "Connect to register this installation."
    @Published private(set) var activationURL: URL?
    @Published private(set) var qrImage: CGImage?
    @Published private(set) var isBusy = false

    private let platform: String
    private let baseURL = (Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_URL") as? String ?? "")
        .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    private let anonKey = Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_ANON_KEY") as? String ?? ""
    private var databaseDeviceID: String?

    init(platform: String) {
        self.platform = platform
    }

    var isConfigured: Bool {
        baseURL.hasPrefix("https://") &&
            !baseURL.contains("YOUR_PROJECT_REF") &&
            !anonKey.isEmpty
    }

    func register() async {
        guard isConfigured else {
            status = "Licensing is not configured. Set DRIFT_SUPABASE_URL and DRIFT_SUPABASE_ANON_KEY in the app build environment."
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
            status = try await entitlementStatus(session: session, deviceID: id)
        } catch {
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
            status = "Scan the QR code with your phone. The pairing link expires in ten minutes."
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
        if entitlement["active"] as? Bool == true,
           entitlement["type"] as? String == "FREE_TRIAL" {
            return "Your seven-day free DRIFT Premium trial is active. No payment is taken during the trial."
        }
        if entitlement["active"] as? Bool == true {
            return "DRIFT Premium active — \\(entitlement["type"] as? String ?? "Premium")."
        }
        return "This device is currently on the free player tier."
    }

    private func authSession() async throws -> String {
        if let saved = AppleLicensingKeychain.load("drift-auth-session"),
           let data = saved.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let refreshToken = object["refresh_token"] as? String {
            do {
                let refreshed = try await post(
                    "/auth/v1/token?grant_type=refresh_token",
                    body: ["refresh_token": refreshToken],
                    isAuthRoute: true
                )
                return try persistSession(refreshed)
            } catch {
                AppleLicensingKeychain.delete("drift-auth-session")
            }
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

    static func delete(_ account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

private enum AppleLicensingError: LocalizedError {
    case invalidResponse
    case invalidConfiguration
    case secureStorageUnavailable
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "The DRIFT licensing service returned an invalid response."
        case .invalidConfiguration:
            return "The DRIFT licensing service URL is invalid."
        case .secureStorageUnavailable:
            return "DRIFT could not securely store this device identity or sign-in session."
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
                    Text("DRIFT Premium").font(.largeTitle.bold())
                    Text("Your free seven-day trial starts when this device is first registered. It does not collect payment details or automatically renew. Premium unlocks the DRIFT player software only; it does not include playlists, channels or streaming content.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Text("DRIFT Device ID").font(.headline)
                    Text(licensing.deviceCode)
                        .font(.system(.title2, design: .monospaced).bold())
                        #if !os(tvOS)
                        .textSelection(.enabled)
                        #endif
                    Text("This is a DRIFT-generated device identifier, not your Wi-Fi or Ethernet MAC address.")
                        .font(.footnote)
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
                    Button(licensing.isBusy ? "Please wait…" : "Show activation QR") {
                        Task { await licensing.createActivationLink() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(licensing.isBusy || !licensing.isConfigured)
                    Button("Refresh licence") {
                        Task { await licensing.refreshEntitlement() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(licensing.isBusy || !licensing.isConfigured)
                    if let url = licensing.activationURL {
                        Link("Open official activation website", destination: url)
                    }
                    Text("A licence is permanently bound to this installation. It cannot be transferred to another device.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .navigationTitle("Device & Activation")
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await licensing.register() }
        }
    }
}
