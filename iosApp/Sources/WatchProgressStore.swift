import Foundation

struct PlaybackProgress: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let position: Double
    let duration: Double
    let updatedAt: Date
    var seriesID: String? = nil
    var seriesTitle: String? = nil
    var season: String? = nil
    var episodeNumber: String? = nil
}

enum WatchProgressStore {
    private static let legacyKey = "drift.ios.watch-progress.v1"

    static func load(profileID: String) -> [String: PlaybackProgress] {
        let key = storageKey(profileID: profileID)
        if let data = UserDefaults.standard.data(forKey: key),
           let progress = try? JSONDecoder().decode([String: PlaybackProgress].self, from: data) {
            return progress
        }

        // Migrate existing progress to the default profile without losing playback history.
        if profileID == "default",
           let data = UserDefaults.standard.data(forKey: legacyKey),
           let progress = try? JSONDecoder().decode([String: PlaybackProgress].self, from: data) {
            UserDefaults.standard.set(data, forKey: key)
            return progress
        }
        return [:]
    }

    static func save(_ progress: [String: PlaybackProgress], profileID: String) {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: storageKey(profileID: profileID))
    }

    static func delete(profileID: String) {
        guard profileID != "default" else { return }
        UserDefaults.standard.removeObject(forKey: storageKey(profileID: profileID))
    }

    private static func storageKey(profileID: String) -> String {
        "drift.ios.watch-progress.v1.\(profileID)"
    }
}
