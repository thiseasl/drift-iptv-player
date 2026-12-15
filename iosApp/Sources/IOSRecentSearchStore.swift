import Foundation

enum IOSRecentSearchStore {
    static let maximumSearches = 6

    static func load(profileID: String) -> [String] {
        UserDefaults.standard.stringArray(forKey: storageKey(profileID: profileID)) ?? []
    }

    @discardableResult
    static func push(_ query: String, profileID: String) -> [String] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return load(profileID: profileID) }
        let updated = ([normalized] + load(profileID: profileID).filter {
            !$0.localizedCaseInsensitiveCompare(normalized).== .orderedSame
        }).prefix(maximumSearches)
        let result = Array(updated)
        UserDefaults.standard.set(result, forKey: storageKey(profileID: profileID))
        return result
    }

    static func clear(profileID: String) {
        UserDefaults.standard.removeObject(forKey: storageKey(profileID: profileID))
    }

    private static func storageKey(profileID: String) -> String {
        "drift.ios.recent-searches.v1.\(profileID)"
    }
}
