import Foundation

struct IOSSavedPlaylist: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var sourceType: String
}

struct IOSPlaylistConfiguration {
    var playlistURL = ""
    var localFileName = ""
    var xmltvURL = ""
    var xtreamServer = ""
    var xtreamUsername = ""
    var xtreamPassword = ""
}

enum IOSPlaylistStoreError: LocalizedError {
    case nameRequired
    case nameTooLong
    case duplicateName
    case limitReached
    case cannotDeleteLast
    case playlistNotFound
    case secureSaveFailed

    var errorDescription: String? {
        switch self {
        case .nameRequired: return "Enter a name for this playlist."
        case .nameTooLong: return "Playlist names must be 80 characters or fewer."
        case .duplicateName: return "A playlist with this name already exists."
        case .limitReached: return "DRIFT supports up to three saved playlists."
        case .cannotDeleteLast: return "At least one saved playlist must remain."
        case .playlistNotFound: return "The selected playlist could not be found."
        case .secureSaveFailed: return "DRIFT could not securely save the playlist details."
        }
    }
}

/**
 * Stores non-secret playlist metadata in UserDefaults and all source URLs,
 * provider credentials and local-file references in Keychain.
 */
enum IOSPlaylistStore {
    static let maximumPlaylists = 3
    private static let recordsKey = "drift.saved.playlists.v1"
    private static let activeIDKey = "drift.active.playlist.id"

    static func load() -> [IOSSavedPlaylist] {
        guard let data = UserDefaults.standard.data(forKey: recordsKey),
              let records = try? JSONDecoder().decode([IOSSavedPlaylist].self, from: data) else {
            return []
        }
        return records
    }

    static func activeID() -> String? {
        UserDefaults.standard.string(forKey: activeIDKey)
    }

    static func setActiveID(_ id: String) {
        UserDefaults.standard.set(id, forKey: activeIDKey)
    }

    static func configuration(for id: String) -> IOSPlaylistConfiguration {
        let prefix = accountPrefix(id)
        return IOSPlaylistConfiguration(
            playlistURL: KeychainStore.load(account: prefix + "m3u-url") ?? "",
            localFileName: KeychainStore.load(account: prefix + "file-name") ?? "",
            xmltvURL: KeychainStore.load(account: prefix + "xmltv-url") ?? "",
            xtreamServer: KeychainStore.load(account: prefix + "xtream-server") ?? "",
            xtreamUsername: KeychainStore.load(account: prefix + "xtream-username") ?? "",
            xtreamPassword: KeychainStore.load(account: prefix + "xtream-password") ?? ""
        )
    }

    @discardableResult
    static func save(
        name candidateName: String,
        existingID: String?,
        sourceType: String,
        configuration: IOSPlaylistConfiguration
    ) throws -> IOSSavedPlaylist {
        var records = load()
        let normalizedName = candidateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedName.isEmpty else { throw IOSPlaylistStoreError.nameRequired }
        guard normalizedName.count <= 80 else { throw IOSPlaylistStoreError.nameTooLong }

        let id: String
        if let existingID {
            guard records.contains(where: { $0.id == existingID }) else {
                throw IOSPlaylistStoreError.playlistNotFound
            }
            id = existingID
        } else {
            guard records.count < maximumPlaylists else { throw IOSPlaylistStoreError.limitReached }
            id = UUID().uuidString.lowercased()
        }

        guard !records.contains(where: {
            $0.id != id && $0.name.caseInsensitiveCompare(normalizedName) == .orderedSame
        }) else {
            throw IOSPlaylistStoreError.duplicateName
        }

        let prefix = accountPrefix(id)
        let values = [
            ("m3u-url", configuration.playlistURL),
            ("file-name", configuration.localFileName),
            ("xmltv-url", configuration.xmltvURL),
            ("xtream-server", configuration.xtreamServer),
            ("xtream-username", configuration.xtreamUsername),
            ("xtream-password", configuration.xtreamPassword)
        ]
        for (key, value) in values {
            let saved = value.isEmpty
                ? KeychainStore.delete(account: prefix + key)
                : KeychainStore.save(value, account: prefix + key)
            guard saved else { throw IOSPlaylistStoreError.secureSaveFailed }
        }

        let record = IOSSavedPlaylist(id: id, name: normalizedName, sourceType: sourceType)
        if let index = records.firstIndex(where: { $0.id == id }) {
            records[index] = record
        } else {
            records.append(record)
        }
        persist(records)
        setActiveID(id)
        return record
    }

    static func rename(id: String, name candidateName: String) throws -> [IOSSavedPlaylist] {
        var records = load()
        guard let index = records.firstIndex(where: { $0.id == id }) else {
            throw IOSPlaylistStoreError.playlistNotFound
        }
        let name = candidateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw IOSPlaylistStoreError.nameRequired }
        guard name.count <= 80 else { throw IOSPlaylistStoreError.nameTooLong }
        guard !records.contains(where: {
            $0.id != id && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }) else {
            throw IOSPlaylistStoreError.duplicateName
        }
        records[index].name = name
        persist(records)
        return records
    }

    static func delete(id: String) throws -> (removed: IOSSavedPlaylist, remaining: [IOSSavedPlaylist]) {
        var records = load()
        guard records.count > 1 else { throw IOSPlaylistStoreError.cannotDeleteLast }
        guard let removed = records.first(where: { $0.id == id }) else {
            throw IOSPlaylistStoreError.playlistNotFound
        }
        records.removeAll { $0.id == id }
        let prefix = accountPrefix(id)
        for key in ["m3u-url", "file-name", "xmltv-url", "xtream-server", "xtream-username", "xtream-password"] {
            _ = KeychainStore.delete(account: prefix + key)
        }
        persist(records)
        if activeID() == id, let next = records.first {
            setActiveID(next.id)
        }
        return (removed, records)
    }

    private static func persist(_ records: [IOSSavedPlaylist]) {
        guard let data = try? JSONEncoder().encode(records) else { return }
        UserDefaults.standard.set(data, forKey: recordsKey)
    }

    private static func accountPrefix(_ id: String) -> String {
        "saved-playlist.\(id)."
    }
}
