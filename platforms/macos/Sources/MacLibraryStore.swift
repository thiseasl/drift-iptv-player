import Foundation

public struct MacWatchProgress: Codable, Equatable {
    public let seconds: Double
    public let duration: Double
    public let updatedAt: Date

    public var isResumeCandidate: Bool {
        seconds >= 15 && duration - seconds >= 15
    }
}

public final class MacLibraryStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func favouriteIDs(profileID: String) -> Set<String> {
        Set(defaults.stringArray(forKey: key("favourites", profileID)) ?? [])
    }

    public func setFavourite(_ isFavourite: Bool, id: String, profileID: String) {
        var ids = favouriteIDs(profileID: profileID)
        if isFavourite { ids.insert(id) } else { ids.remove(id) }
        defaults.set(Array(ids).sorted(), forKey: key("favourites", profileID))
    }

    public func recentlyWatched(profileID: String) -> [String] {
        Array((defaults.stringArray(forKey: key("recent", profileID)) ?? []).prefix(100))
    }

    public func recordRecentlyWatched(id: String, profileID: String) {
        var ids = recentlyWatched(profileID: profileID).filter { $0 != id }
        ids.insert(id, at: 0)
        defaults.set(Array(ids.prefix(100)), forKey: key("recent", profileID))
    }

    public func watchProgress(profileID: String) -> [String: MacWatchProgress] {
        guard let data = defaults.data(forKey: key("progress", profileID)),
              let value = try? JSONDecoder().decode([String: MacWatchProgress].self, from: data)
        else { return [:] }
        return value
    }

    public func saveWatchProgress(id: String, seconds: Double, duration: Double, profileID: String) {
        var progress = watchProgress(profileID: profileID)
        guard seconds.isFinite, duration.isFinite, seconds >= 0,
              duration >= 15, seconds <= duration else { return }
        progress[id] = MacWatchProgress(seconds: seconds, duration: duration, updatedAt: .now)
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: key("progress", profileID))
        }
    }

    public func renameProfile(from oldID: String, to newID: String) {
        guard oldID != newID else { return }
        for name in ["favourites", "recent", "progress"] {
            let oldKey = key(name, oldID)
            if let value = defaults.object(forKey: oldKey) {
                defaults.set(value, forKey: key(name, newID))
            }
            defaults.removeObject(forKey: oldKey)
        }
    }

    public func deleteProfile(_ profileID: String) {
        for name in ["favourites", "recent", "progress"] {
            defaults.removeObject(forKey: key(name, profileID))
        }
    }

    private func key(_ name: String, _ profileID: String) -> String {
        "drift.macos.\(name).\(profileID)"
    }
}
