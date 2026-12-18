import Foundation
import Security

enum KeychainStore {
    private static let service = Bundle.main.bundleIdentifier ?? "com.drift.iptvplayer.ios"
    // XCTest uses an isolated in-memory backend so persistence rules can be tested
    // without depending on the simulator's boot/unlock state. Production never enables it.
    private static var inMemoryValues: [String: String]?

    static func useInMemoryStorageForTesting() {
        inMemoryValues = [:]
    }

    static func resetInMemoryStorageForTesting() {
        inMemoryValues = nil
    }

    /// Saves or replaces a value without creating duplicate generic-password items.
    /// Returns false when Keychain rejects the operation so callers can surface a
    /// persistence error instead of silently claiming that credentials were saved.
    @discardableResult
    static func save(_ value: String, account: String) -> Bool {
        if inMemoryValues != nil {
            inMemoryValues?[account] = value
            return true
        }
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
        if updateStatus == errSecSuccess {
            return true
        }
        guard updateStatus == errSecItemNotFound else {
            return false
        }

        var item = identity
        attributes.forEach { item[$0.key] = $0.value }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func load(account: String) -> String? {
        try? loadResult(account: account)
    }

    /// Distinguishes a missing item from a Keychain access failure. Licensing must
    /// never interpret a locked/unavailable Keychain as a first launch and create a
    /// replacement anonymous identity.
    static func loadResult(account: String) throws -> String? {
        if let inMemoryValues {
            return inMemoryValues[account]
        }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainStoreError.status(status)
        }
        guard let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            throw KeychainStoreError.invalidData
        }
        return value
    }

    @discardableResult
    static func delete(account: String) -> Bool {
        if inMemoryValues != nil {
            inMemoryValues?.removeValue(forKey: account)
            return true
        }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}


enum KeychainStoreError: Error {
    case status(OSStatus)
    case invalidData
}
