import Combine
import CoreImage
import CoreImage.CIFilterBuiltins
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

    @Published private(set) var deviceCode = "Not registered"
    @Published private(set) var status = "Connect to register this installation."
    @Published private(set) var activationURL: URL?
    @Published private(set) var qrImage: CGImage?
    @Published private(set) var isBusy = false

    private struct Device: Decodable {
        let id: String
        let deviceId: String
    }

    private var databaseDeviceID: String?
    private let baseURL = (Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_URL") as? String ?? "")
        .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    private let anonKey = Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_ANON_KEY") as? String ?? ""

    var isConfigured: Bool {
        baseURL.hasPrefix("https://") &&
            !baseURL.contains("YOUR_PROJECT_REF") &&
            !anonKey.isEmpty
    }

    func register() async {
        guard isConfigured else {
            status = "Licensing is not configured in this build. Set DRIFT_SUPABASE_URL and DRIFT_SUPABASE_ANON_KEY in the Xcode build environment."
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
            status = try await entitlementStatus(session: session, deviceID: id)
        } catch {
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
            status = "Scan the QR code with your phone. The pairing link expires in ten minutes."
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
        if entitlement["active"] as? Bool == true,
           entitlement["type"] as? String == "FREE_TRIAL" {
            return "Your seven-day free DRIFT Premium trial is active. No payment is taken during the trial."
        }
        if entitlement["active"] as? Bool == true {
            return "DRIFT Premium active — \(entitlement["type"] as? String ?? "Premium")."
        }
        return "This device is currently on the free player tier."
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
            // Keep the existing anonymous identity if refresh fails. Creating a new
            // anonymous user here would create a different device record and orphan a
            // paid licence permanently bound to the original record.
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
            return "The DRIFT licensing service returned an invalid response."
        case .secureStorageUnavailable:
            return "DRIFT could not access its secure licensing storage. Unlock the device and try again; do not reinstall the app."
        case .savedSessionUnreadable:
            return "The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence."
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
                    Text("DRIFT Premium")
                        .font(.largeTitle.bold())
                    Text("Your free seven-day trial starts when this device is first registered. It does not collect payment details or automatically renew. Premium unlocks the DRIFT player software only; it does not include playlists, channels or streaming content.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Text("DRIFT Device ID")
                        .font(.headline)
                    Text(licensing.deviceCode)
                        .font(.system(.title2, design: .monospaced).bold())
                        .textSelection(.enabled)
                        .accessibilityIdentifier("premium.device-id")
                    Text("This is a DRIFT-generated device identifier, not your Wi-Fi or Ethernet MAC address.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Copy Device ID") {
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
                        ShareLink(item: url) {
                            Label("Share activation link", systemImage: "square.and.arrow.up")
                        }
                    }
                    Text("A licence is permanently bound to this installation. It cannot be transferred to another device.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .navigationTitle("Device & Activation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await licensing.register() }
            .alert("Copied", isPresented: $copied) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your DRIFT Device ID has been copied.")
            }
        }
    }
}
