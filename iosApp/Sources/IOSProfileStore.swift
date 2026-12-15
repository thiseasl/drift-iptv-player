import Foundation

struct IOSProfile: Codable, Identifiable, Equatable {
    let id: String
    var name: String
}

enum IOSProfileStore {
    private static let profilesKey = "drift.ios.profiles.v1"
    private static let activeProfileKey = "drift.ios.active-profile.v1"
    private static let legacyFavoritesKey = "drift.ios.favorite-channel-ids"
    private static let kidsProfileIDsKey = "drift.ios.kids-profile-ids.v1"

    static let defaultProfile = IOSProfile(id: "default", name: "Default")

    static func loadProfiles() -> [IOSProfile] {
        if let data = UserDefaults.standard.data(forKey: profilesKey),
           let profiles = try? JSONDecoder().decode([IOSProfile].self, from: data),
           !profiles.isEmpty {
            return profiles
        }
        saveProfiles([defaultProfile])
        return [defaultProfile]
    }

    static func saveProfiles(_ profiles: [IOSProfile]) {
        guard let data = try? JSONEncoder().encode(profiles), !profiles.isEmpty else { return }
        UserDefaults.standard.set(data, forKey: profilesKey)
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

    static func favoritesKey(profileID: String) -> String {
        "drift.ios.favorite-channel-ids.\(profileID)"
    }

    static func loadFavoriteIDs(profileID: String) -> Set<String> {
        let key = favoritesKey(profileID: profileID)
        if let values = UserDefaults.standard.stringArray(forKey: key) {
            return Set(values)
        }
        // Migrate the original single-profile favourites into the default profile.
        if profileID == defaultProfile.id,
           let legacy = UserDefaults.standard.stringArray(forKey: legacyFavoritesKey) {
            UserDefaults.standard.set(legacy, forKey: key)
            return Set(legacy)
        }
        return []
    }

    static func saveFavoriteIDs(_ ids: Set<String>, profileID: String) {
        UserDefaults.standard.set(ids.sorted(), forKey: favoritesKey(profileID: profileID))
    }

    static func loadKidsProfileIDs() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: kidsProfileIDsKey) ?? [])
    }

    static func setKidsMode(_ enabled: Bool, profileID: String) {
        guard loadProfiles().contains(where: { $0.id == profileID }) else { return }
        var ids = loadKidsProfileIDs()
        if enabled {
            ids.insert(profileID)
        } else {
            ids.remove(profileID)
        }
        UserDefaults.standard.set(ids.sorted(), forKey: kidsProfileIDsKey)
    }

    static func deleteProfileData(profileID: String) {
        guard profileID != defaultProfile.id else { return }
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: favoritesKey(profileID: profileID))
        IOSRecentSearchStore.clear(profileID: profileID)
        // The profile row has already been removed by the caller, so setKidsMode's
        // existence guard would reject cleanup here. Remove the stale ID directly.
        var kidsIDs = loadKidsProfileIDs()
        kidsIDs.remove(profileID)
        defaults.set(kidsIDs.sorted(), forKey: kidsProfileIDsKey)
    }
}
