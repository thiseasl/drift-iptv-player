import CryptoKit
import Foundation
import Security

/// Stores a salted Kids Mode PIN hash in the device Keychain.
/// The PIN is required to disable parental filtering or leave a Kids Mode profile.
enum IOSKidsModePINStore {
    private static let pinAccount = "kids-mode-pin-hash"
    private static let saltAccount = "kids-mode-pin-salt"

    static var hasPIN: Bool {
        ((try? KeychainStore.loadResult(account: pinAccount)) ?? nil)?.isEmpty == false
    }

    /// Unavailable Keychain reads must not be treated as an unset PIN.
    static func pinIsAvailable() -> Bool? {
        do {
            return !(try KeychainStore.loadResult(account: pinAccount) ?? "").isEmpty
        } catch {
            return nil
        }
    }

    static func isValidPIN(_ pin: String) -> Bool {
        (6...12).contains(pin.count) && pin.allSatisfy(\.isNumber)
    }

    @discardableResult
    static func save(_ pin: String) -> Bool {
        guard isValidPIN(pin) else { return false }
        let salt = randomSalt()
        guard KeychainStore.save(salt, account: saltAccount) else { return false }
        return KeychainStore.save(hash(pin, salt: salt), account: pinAccount)
    }

    static func verify(_ pin: String) -> Bool {
        guard isValidPIN(pin),
              let salt = KeychainStore.load(account: saltAccount),
              let stored = KeychainStore.load(account: pinAccount),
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
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status != errSecSuccess {
            return UUID().uuidString
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
}
