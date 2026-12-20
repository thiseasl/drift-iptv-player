import CryptoKit
import Foundation
import Security

/// Device-only Kids Mode PIN for tvOS. The Keychain stores a salted hash, never the PIN.
enum TVKidsModePINStore {
    private static let service = "com.drift.iptvplayer.tvOS"
    private static let pinAccount = "kids-mode-pin-hash"
    private static let saltAccount = "kids-mode-pin-salt"

    static var hasPIN: Bool {
        !(load(pinAccount) ?? "").isEmpty
    }

    static func isValidPIN(_ pin: String) -> Bool {
        (6...12).contains(pin.count) && pin.allSatisfy(\.isNumber)
    }

    static func save(_ pin: String) -> Bool {
        guard isValidPIN(pin) else { return false }
        let salt = randomSalt()
        return save(salt, account: saltAccount) && save(hash(pin, salt: salt), account: pinAccount)
    }

    static func verify(_ pin: String) -> Bool {
        guard isValidPIN(pin),
              let salt = load(saltAccount),
              let stored = load(pinAccount),
              !salt.isEmpty, !stored.isEmpty else { return false }
        return stored == hash(pin, salt: salt)
    }

    private static func hash(_ pin: String, salt: String) -> String {
        SHA256.hash(data: Data("\(salt):\(pin)".utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    private static func randomSalt() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            return UUID().uuidString
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func load(_ account: String) -> String? {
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

    private static func save(_ value: String, account: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        let identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(identity as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        guard updateStatus == errSecItemNotFound else { return false }
        var item = identity
        attributes.forEach { item[$0.key] = $0.value }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
