import CryptoKit
import Foundation

struct IOSRecentWatchEntry: Codable, Identifiable, Equatable {
    let id: String
    let watchedAt: Date
}

enum IOSRecentWatchStore {
    private static let maximumEntries = 50

    static func itemKey(channelID: String, playlistID: String) -> String {
        let sourceScopedID = playlistID + "\u{0}" + channelID
        return SHA256.hash(data: Data(sourceScopedID.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    static func load(profileID: String) -> [IOSRecentWatchEntry] {
        guard let data = UserDefaults.standard.data(forKey: storageKey(profileID: profileID)),
              let entries = try? JSONDecoder().decode([IOSRecentWatchEntry].self, from: data) else {
            return []
        }
        return Array(entries.sorted { $0.watchedAt > $1.watchedAt }.prefix(maximumEntries))
    }

    @discardableResult
    static func record(
        channelID: String,
        playlistID: String,
        profileID: String,
        now: Date = Date()
    ) -> [IOSRecentWatchEntry] {
        let key = itemKey(channelID: channelID, playlistID: playlistID)
        var entries = load(profileID: profileID)
        entries.removeAll { $0.id == key }
        entries.insert(IOSRecentWatchEntry(id: key, watchedAt: now), at: 0)
        let bounded = Array(entries.prefix(maximumEntries))
        guard let data = try? JSONEncoder().encode(bounded) else { return entries }
        UserDefaults.standard.set(data, forKey: storageKey(profileID: profileID))
        return bounded
    }

    static func delete(profileID: String) {
        guard profileID != "default" else { return }
        UserDefaults.standard.removeObject(forKey: storageKey(profileID: profileID))
    }

    private static func storageKey(profileID: String) -> String {
        "drift.ios.recent-watch.v1.\(profileID)"
    }
}
