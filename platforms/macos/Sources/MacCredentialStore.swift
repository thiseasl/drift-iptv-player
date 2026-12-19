import Foundation
import Security

public struct MacSavedSource: Codable, Equatable {
    public enum Kind: String, Codable {
        case m3u
        case xtream
    }

    public let kind: Kind
    public let playlistURL: String
    public let epgURL: String
    public let server: String
    public let username: String
    public let password: String

    public init(kind: Kind, playlistURL: String = "", epgURL: String = "",
                server: String = "", username: String = "", password: String = "") {
        self.kind = kind
        self.playlistURL = playlistURL
        self.epgURL = epgURL
        self.server = server
        self.username = username
        self.password = password
    }
}

public enum MacCredentialStore {
    private static let service = "com.drift.iptvplayer.macos.sources"
    private static let account = "active-source"

    public static func load() -> MacSavedSource? {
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
        return try? JSONDecoder().decode(MacSavedSource.self, from: data)
    }

    public static func save(_ source: MacSavedSource) throws {
        let data = try JSONEncoder().encode(source)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var insertion = query
            attributes.forEach { insertion[$0.key] = $0.value }
            let addStatus = SecItemAdd(insertion as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw StoreError.keychain(addStatus) }
        } else if status != errSecSuccess {
            throw StoreError.keychain(status)
        }
    }

    public static func delete() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw StoreError.keychain(status)
        }
    }

    public enum StoreError: Error {
        case keychain(OSStatus)
    }
}
