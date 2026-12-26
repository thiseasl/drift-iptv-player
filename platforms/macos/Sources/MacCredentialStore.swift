import Foundation
import Security

public struct MacSavedSource: Codable, Equatable, Identifiable {
    public enum Kind: String, Codable {
        case m3u
        case xtream
    }

    public let id: String
    public var name: String
    public let kind: Kind
    public let playlistURL: String
    public let epgURL: String
    public let server: String
    public let username: String
    public let password: String

    public init(id: String = UUID().uuidString, name: String = "", kind: Kind, playlistURL: String = "", epgURL: String = "",
                server: String = "", username: String = "", password: String = "") {
        self.id = id
        self.name = name
        self.kind = kind
        self.playlistURL = playlistURL
        self.epgURL = epgURL
        self.server = server
        self.username = username
        self.password = password
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        kind = try container.decode(Kind.self, forKey: .kind)
        playlistURL = try container.decodeIfPresent(String.self, forKey: .playlistURL) ?? ""
        epgURL = try container.decodeIfPresent(String.self, forKey: .epgURL) ?? ""
        server = try container.decodeIfPresent(String.self, forKey: .server) ?? ""
        username = try container.decodeIfPresent(String.self, forKey: .username) ?? ""
        password = try container.decodeIfPresent(String.self, forKey: .password) ?? ""
    }

    public var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if kind == .m3u, let host = URL(string: playlistURL)?.host, !host.isEmpty { return host }
        if !username.isEmpty { return username }
        if !server.isEmpty { return server }
        return kind == .m3u ? "Playlist" : "Xtream"
    }

    public func matches(_ other: MacSavedSource) -> Bool {
        if kind != other.kind { return false }
        if kind == .m3u { return playlistURL == other.playlistURL }
        return server.caseInsensitiveCompare(other.server) == .orderedSame && username == other.username
    }
}

public enum MacCredentialStore {
    public static let maximumSources = 8
    private static let service = "com.drift.iptvplayer.macos.sources"
    private static let account = "active-source"
    private static let listAccount = "saved-sources"

    public static func load() -> MacSavedSource? {
        loadAll().first
    }

    public static func loadAll() -> [MacSavedSource] {
        if let listed = read([MacSavedSource].self, account: listAccount), !listed.isEmpty {
            return Array(listed.prefix(maximumSources))
        }
        if let legacy = read(MacSavedSource.self, account: account) {
            return [legacy]
        }
        return []
    }

    public static func save(_ source: MacSavedSource) throws {
        var sources = loadAll().filter { !$0.matches(source) && $0.id != source.id }
        sources.insert(source, at: 0)
        try write(Array(sources.prefix(maximumSources)), account: listAccount)
        try write(source, account: account)
    }

    public static func select(id: String) throws {
        guard let source = loadAll().first(where: { $0.id == id }) else { return }
        try save(source)
    }

    public static func rename(id: String, name: String) throws {
        var sources = loadAll()
        guard let index = sources.firstIndex(where: { $0.id == id }) else { return }
        sources[index].name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
        try write(Array(sources.prefix(maximumSources)), account: listAccount)
        if load()?.id == id {
            try write(sources[index], account: account)
        }
    }

    public static func delete() throws {
        if let active = load() {
            try delete(id: active.id)
            return
        }
        try deleteAll()
    }

    public static func delete(id: String) throws {
        var sources = loadAll()
        sources.removeAll { $0.id == id }
        if sources.isEmpty {
            try deleteAccount(listAccount)
            try deleteAccount(account)
            return
        }
        try write(sources, account: listAccount)
        try write(sources[0], account: account)
    }

    public static func deleteAll() throws {
        try deleteAccount(listAccount)
        try deleteAccount(account)
    }

    private static func read<T: Decodable>(_ type: T.Type, account: String) -> T? {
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
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func write<T: Encodable>(_ value: T, account: String) throws {
        let data = try JSONEncoder().encode(value)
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

    private static func deleteAccount(_ account: String) throws {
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
