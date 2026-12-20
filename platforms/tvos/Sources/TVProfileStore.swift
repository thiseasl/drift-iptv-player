import Foundation

struct TVProfile: Codable, Identifiable, Equatable {
    let id: String
    var name: String
}

/// Profile-scoped tvOS library keys. Legacy unscoped favourites, history and
/// progress migrate into the default profile on first launch.
enum TVProfileStore {
    static let maximumProfiles = 8
    static let maximumNameLength = 24
    static let defaultProfile = TVProfile(id: "default", name: "Default")

    private static let profilesKey = "drift.tvos.profiles.v1"
    private static let activeProfileKey = "drift.tvos.active-profile.v1"
    private static let kidsProfileIDsKey = "drift.tvos.kids-profile-ids.v1"
    private static let legacyFavoritesKey = "favoriteStreamURLs"
    private static let legacyRecentKey = "recentlyWatchedStreamIDs"
    private static let legacyProgressKey = "watchProgressSeconds"

    static func loadProfiles() -> [TVProfile] {
        if let data = UserDefaults.standard.data(forKey: profilesKey),
           let profiles = try? JSONDecoder().decode([TVProfile].self, from: data),
           !profiles.isEmpty {
            return Array(profiles.prefix(maximumProfiles))
        }
        saveProfiles([defaultProfile])
        return [defaultProfile]
    }

    static func saveProfiles(_ profiles: [TVProfile]) {
        let bounded = Array(profiles.prefix(maximumProfiles))
        guard let data = try? JSONEncoder().encode(bounded), !bounded.isEmpty else { return }
        UserDefaults.standard.set(data, forKey: profilesKey)
    }

    static func validatedName(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= maximumNameLength else { return nil }
        return name
    }

    static func loadActiveProfileID() -> String {
        let profiles = loadProfiles()
        if let stored = UserDefaults.standard.string(forKey: activeProfileKey),
           profiles.contains(where: { $0.id == stored }) {
            return stored
        }
        UserDefaults.standard.set(defaultProfile.id, forKey: activeProfileKey)
        return defaultProfile.id
    }

    static func saveActiveProfileID(_ id: String) {
        guard loadProfiles().contains(where: { $0.id == id }) else { return }
        UserDefaults.standard.set(id, forKey: activeProfileKey)
    }

    static func loadFavoriteIDs(profileID: String) -> Set<String> {
        let key = favoritesKey(profileID)
        if let values = UserDefaults.standard.stringArray(forKey: key) {
            return Set(values)
        }
        if profileID == defaultProfile.id,
           let legacy = UserDefaults.standard.stringArray(forKey: legacyFavoritesKey) {
            UserDefaults.standard.set(legacy, forKey: key)
            return Set(legacy)
        }
        return []
    }

    static func saveFavoriteIDs(_ ids: Set<String>, profileID: String) {
        UserDefaults.standard.set(ids.sorted(), forKey: favoritesKey(profileID))
    }

    static func loadRecentlyWatched(profileID: String) -> [String] {
        let key = recentKey(profileID)
        if let values = UserDefaults.standard.stringArray(forKey: key) {
            return Array(values.prefix(50))
        }
        if profileID == defaultProfile.id,
           let legacy = UserDefaults.standard.stringArray(forKey: legacyRecentKey) {
            UserDefaults.standard.set(legacy, forKey: key)
            return Array(legacy.prefix(50))
        }
        return []
    }

    static func saveRecentlyWatched(_ ids: [String], profileID: String) {
        UserDefaults.standard.set(Array(ids.prefix(50)), forKey: recentKey(profileID))
    }

    static func loadWatchProgress(profileID: String) -> [String: Double] {
        let key = progressKey(profileID)
        if let values = UserDefaults.standard.dictionary(forKey: key) as? [String: Double] {
            return values
        }
        if profileID == defaultProfile.id,
           let legacy = UserDefaults.standard.dictionary(forKey: legacyProgressKey) as? [String: Double] {
            UserDefaults.standard.set(legacy, forKey: key)
            return legacy
        }
        return [:]
    }

    static func saveWatchProgress(_ values: [String: Double], profileID: String) {
        UserDefaults.standard.set(values, forKey: progressKey(profileID))
    }

    static func loadKidsProfileIDs() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: kidsProfileIDsKey) ?? [])
    }

    static func setKidsMode(_ enabled: Bool, profileID: String) {
        guard loadProfiles().contains(where: { $0.id == profileID }) else { return }
        var ids = loadKidsProfileIDs()
        if enabled { ids.insert(profileID) } else { ids.remove(profileID) }
        UserDefaults.standard.set(ids.sorted(), forKey: kidsProfileIDsKey)
    }

    static func deleteProfileData(profileID: String) {
        guard profileID != defaultProfile.id else { return }
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: favoritesKey(profileID))
        defaults.removeObject(forKey: recentKey(profileID))
        defaults.removeObject(forKey: progressKey(profileID))
        var kidsIDs = loadKidsProfileIDs()
        kidsIDs.remove(profileID)
        defaults.set(kidsIDs.sorted(), forKey: kidsProfileIDsKey)
    }

    private static func favoritesKey(_ profileID: String) -> String {
        "drift.tvos.favorite-ids.\(profileID)"
    }

    private static func recentKey(_ profileID: String) -> String {
        "drift.tvos.recent-ids.\(profileID)"
    }

    private static func progressKey(_ profileID: String) -> String {
        "drift.tvos.watch-progress.\(profileID)"
    }
}
