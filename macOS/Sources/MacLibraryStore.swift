import Foundation

struct MacWatchProgress: Codable, Equatable {
    let seconds: Double
    let duration: Double
    let updatedAt: Date

    var isResumeCandidate: Bool {
        seconds >= 15 && duration - seconds >= 15
    }
}

final class MacLibraryStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func favouriteIDs(profileID: String) -> Set<String> {
        Set(defaults.stringArray(forKey: key("favourites", profileID)) ?? [])
    }

    func setFavourite(_ isFavourite: Bool, id: String, profileID: String) {
        var ids = favouriteIDs(profileID: profileID)
        if isFavourite { ids.insert(id) } else { ids.remove(id) }
        defaults.set(Array(ids).sorted(), forKey: key("favourites", profileID))
    }

    func recentlyWatched(profileID: String) -> [String] {
        Array((defaults.stringArray(forKey: key("recent", profileID)) ?? []).prefix(100))
    }

    func recordRecentlyWatched(id: String, profileID: String) {
        var ids = recentlyWatched(profileID: profileID).filter { $0 != id }
        ids.insert(id, at: 0)
        defaults.set(Array(ids.prefix(100)), forKey: key("recent", profileID))
    }

    func watchProgress(profileID: String) -> [String: MacWatchProgress] {
        guard let data = defaults.data(forKey: key("progress", profileID)),
              let value = try? JSONDecoder().decode([String: MacWatchProgress].self, from: data)
        else { return [:] }
        return value
    }

    func saveWatchProgress(id: String, seconds: Double, duration: Double, profileID: String) {
        var progress = watchProgress(profileID: profileID)
        guard seconds.isFinite, duration.isFinite, seconds >= 0,
              duration >= 15, seconds <= duration else { return }
        progress[id] = MacWatchProgress(seconds: seconds, duration: duration, updatedAt: .now)
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: key("progress", profileID))
        }
    }

    private func key(_ name: String, _ profileID: String) -> String {
        "drift.macos.\(name).\(profileID)"
    }
}
