import Foundation

struct PlaybackProgress: Codable, Identifiable {
    let id: String
    let title: String
    let position: Double
    let duration: Double
    let updatedAt: Date
}

enum WatchProgressStore {
    private static let key = "drift.ios.watch-progress.v1"

    static func load() -> [String: PlaybackProgress] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let progress = try? JSONDecoder().decode([String: PlaybackProgress].self, from: data) else {
            return [:]
        }
        return progress
    }

    static func save(_ progress: [String: PlaybackProgress]) {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
