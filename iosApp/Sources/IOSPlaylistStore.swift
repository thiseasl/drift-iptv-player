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
    case metadataSaveFailed

    var errorDescription: String? {
        switch self {
        case .nameRequired: return "Enter a name for this playlist."
        case .nameTooLong: return "Playlist names must be 80 characters or fewer."
        case .duplicateName: return "A playlist with this name already exists."
        case .limitReached: return "DRIFT supports up to three saved playlists."
        case .cannotDeleteLast: return "At least one saved playlist must remain."
        case .playlistNotFound: return "The selected playlist could not be found."
        case .secureSaveFailed: return "DRIFT could not securely save the playlist details."
        case .metadataSaveFailed: return "DRIFT could not save the playlist list. Your previous playlists were preserved."
        }
    }
}

/**
 * Stores non-secret playlist metadata in UserDefaults and source URLs,
 * provider credentials and local-file references in Keychain.
 */
enum IOSPlaylistStore {
    static let maximumPlaylists = 3
    private static let recordsKey = "drift.saved.playlists.v1"
    private static let activeIDKey = "drift.active.playlist.id"
    private static let legacyMigrationKey = "drift.saved.playlists.legacy-migrated.v1"

    private static let credentialKeys = [
        "m3u-url", "file-name", "xmltv-url",
        "xtream-server", "xtream-username", "xtream-password"
    ]

    static func load() -> [IOSSavedPlaylist] {
        guard let data = UserDefaults.standard.data(forKey: recordsKey),
              let records = try? JSONDecoder().decode([IOSSavedPlaylist].self, from: data) else {
            return []
        }
        return records
    }

    /// Imports the single-source settings used by earlier DRIFT iOS builds.
    /// This keeps existing users' configured playlists after upgrading.
    static func loadMigratingLegacySource() -> [IOSSavedPlaylist] {
        let records = load()
        guard records.isEmpty,
              !UserDefaults.standard.bool(forKey: legacyMigrationKey) else {
            return records
        }

        let legacyURL = KeychainStore.load(account: "active-playlist-url") ?? ""
        let legacyFile = KeychainStore.load(account: "active-playlist-file") ?? ""
        let legacyXMLTV = KeychainStore.load(account: "playlist-xmltv-url") ?? ""
        let legacyServer = KeychainStore.load(account: "xtream-server") ?? ""
        let legacyUsername = KeychainStore.load(account: "xtream-username") ?? ""
        let legacyPassword = KeychainStore.load(account: "xtream-password") ?? ""
        let legacyType = KeychainStore.load(account: "active-source-type") ??
            (legacyServer.isEmpty ? (legacyFile.isEmpty ? "M3U" : "M3UFile") : "Xtream")

        let hasSource = !legacyURL.isEmpty || !legacyFile.isEmpty ||
            (!legacyServer.isEmpty && !legacyUsername.isEmpty && !legacyPassword.isEmpty)
        guard hasSource else {
            UserDefaults.standard.set(true, forKey: legacyMigrationKey)
            return records
        }

        let configuration = IOSPlaylistConfiguration(
            playlistURL: legacyURL,
            localFileName: legacyFile,
            xmltvURL: legacyXMLTV,
            xtreamServer: legacyServer,
            xtreamUsername: legacyUsername,
            xtreamPassword: legacyPassword
        )
        do {
            let saved = try save(
                name: "My playlist",
                existingID: nil,
                sourceType: legacyType,
                configuration: configuration
            )
            UserDefaults.standard.set(true, forKey: legacyMigrationKey)
            return [saved]
        } catch {
            // Leave the migration marker unset so a later launch can retry.
            return records
        }
    }

    /// Resolves the selected saved source for initial SwiftUI state restoration.
    static func initialConfiguration() -> IOSPlaylistConfiguration {
        let records = loadMigratingLegacySource()
        guard let id = activeID() ?? records.first?.id else {
            return IOSPlaylistConfiguration(
                playlistURL: KeychainStore.load(account: "active-playlist-url") ?? "",
                localFileName: KeychainStore.load(account: "active-playlist-file") ?? "",
                xmltvURL: KeychainStore.load(account: "playlist-xmltv-url") ?? "",
                xtreamServer: KeychainStore.load(account: "xtream-server") ?? "",
                xtreamUsername: KeychainStore.load(account: "xtream-username") ?? "",
                xtreamPassword: KeychainStore.load(account: "xtream-password") ?? ""
            )
        }
        return configuration(for: id)
    }

    static func initialSourceType() -> String {
        let records = loadMigratingLegacySource()
        if let id = activeID() ?? records.first?.id,
           let playlist = records.first(where: { $0.id == id }) {
            return playlist.sourceType
        }
        return KeychainStore.load(account: "active-source-type") ??
            ((KeychainStore.load(account: "xtream-server") == nil) ? "M3U" : "Xtream")
    }

    #if DEBUG
    /// Seeds playlist metadata without creating a real provider source for UI automation.
    /// The empty configuration deliberately prevents the app launch task from making a network request.
    static func seedForUITesting() -> IOSSavedPlaylist? {
        let existing = load()
        if let first = existing.first { return first }
        let record = IOSSavedPlaylist(
            id: UUID().uuidString.lowercased(),
            name: "UI Test Playlist",
            sourceType: "M3U"
        )
        do {
            try persist([record])
            setActiveID(record.id)
            return record
        } catch {
            return nil
        }
    }
    #endif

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
        let previousValues = Dictionary(uniqueKeysWithValues: credentialKeys.map {
            ($0, KeychainStore.load(account: prefix + $0))
        })

        for (key, value) in values {
            let saved = value.isEmpty
                ? KeychainStore.delete(account: prefix + key)
                : KeychainStore.save(value, account: prefix + key)
            guard saved else {
                // Roll back every item already touched so a partial write cannot
                // leave credentials and source metadata from different versions.
                for rollbackKey in credentialKeys {
                    if let previous = previousValues[rollbackKey] ?? nil {
                        _ = KeychainStore.save(previous, account: prefix + rollbackKey)
                    } else {
                        _ = KeychainStore.delete(account: prefix + rollbackKey)
                    }
                }
                throw IOSPlaylistStoreError.secureSaveFailed
            }
        }

        let record = IOSSavedPlaylist(id: id, name: normalizedName, sourceType: sourceType)
        if let index = records.firstIndex(where: { $0.id == id }) {
            records[index] = record
        } else {
            records.append(record)
        }
        do {
            try persist(records)
        } catch {
            for rollbackKey in credentialKeys {
                if let previous = previousValues[rollbackKey] ?? nil {
                    _ = KeychainStore.save(previous, account: prefix + rollbackKey)
                } else {
                    _ = KeychainStore.delete(account: prefix + rollbackKey)
                }
            }
            throw error
        }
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
        try persist(records)
        return records
    }

    static func delete(id: String) throws -> (removed: IOSSavedPlaylist, remaining: [IOSSavedPlaylist]) {
        var records = load()
        guard records.count > 1 else { throw IOSPlaylistStoreError.cannotDeleteLast }
        guard let removed = records.first(where: { $0.id == id }) else {
            throw IOSPlaylistStoreError.playlistNotFound
        }

        let prefix = accountPrefix(id)
        let previousValues = Dictionary(uniqueKeysWithValues: credentialKeys.map {
            ($0, KeychainStore.load(account: prefix + $0))
        })

        func restoreCredentials() {
            for key in credentialKeys {
                if let previous = previousValues[key] ?? nil {
                    _ = KeychainStore.save(previous, account: prefix + key)
                } else {
                    _ = KeychainStore.delete(account: prefix + key)
                }
            }
        }

        for key in credentialKeys {
            guard KeychainStore.delete(account: prefix + key) else {
                restoreCredentials()
                throw IOSPlaylistStoreError.secureSaveFailed
            }
        }
        records.removeAll { $0.id == id }
        do {
            try persist(records)
        } catch {
            restoreCredentials()
            throw error
        }
        if activeID() == id, let next = records.first {
            setActiveID(next.id)
        }
        return (removed, records)
    }

    private static func persist(_ records: [IOSSavedPlaylist]) throws {
        guard let data = try? JSONEncoder().encode(records) else {
            throw IOSPlaylistStoreError.metadataSaveFailed
        }
        UserDefaults.standard.set(data, forKey: recordsKey)
        guard UserDefaults.standard.data(forKey: recordsKey) == data else {
            throw IOSPlaylistStoreError.metadataSaveFailed
        }
    }

    private static func accountPrefix(_ id: String) -> String {
        "saved-playlist.\(id)."
    }
}
