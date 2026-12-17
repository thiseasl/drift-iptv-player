import XCTest
@testable import DRIFT

final class IOSWatchProgressStoreTests: XCTestCase {
    func testProgressIsIsolatedPerProfileAndCanBeDeleted() {
        let profileID = "test-watch-\(UUID().uuidString)"
        let progress = PlaybackProgress(
            id: "movie-123",
            title: "Test movie",
            position: 42,
            duration: 100,
            updatedAt: Date(),
            seriesID: "series-42",
            seriesTitle: "Test series",
            season: "2",
            episodeNumber: "4"
        )
        defer { WatchProgressStore.delete(profileID: profileID) }

        WatchProgressStore.save([progress.id: progress], profileID: profileID)

        XCTAssertEqual(WatchProgressStore.load(profileID: profileID)[progress.id], progress)
        XCTAssertTrue(WatchProgressStore.load(profileID: "other-\(profileID)").isEmpty)

        WatchProgressStore.delete(profileID: profileID)
        XCTAssertTrue(WatchProgressStore.load(profileID: profileID).isEmpty)
    }

    func testLegacyProgressWithoutSeriesMetadataStillDecodes() throws {
        let legacy = """
        {"id":"legacy-movie","title":"Legacy movie","position":25,"duration":90,"updatedAt":0}
        """
        let progress = try JSONDecoder().decode(PlaybackProgress.self, from: Data(legacy.utf8))

        XCTAssertEqual(progress.id, "legacy-movie")
        XCTAssertNil(progress.seriesID)
        XCTAssertNil(progress.seriesTitle)
        XCTAssertNil(progress.season)
        XCTAssertNil(progress.episodeNumber)
    }
    func testDefaultProfileMigratesLegacyWatchProgress() throws {
        let defaults = UserDefaults.standard
        let legacyKey = "drift.ios.watch-progress.v1"
        let defaultKey = "drift.ios.watch-progress.v1.default"
        let originalLegacy = defaults.data(forKey: legacyKey)
        let originalDefault = defaults.data(forKey: defaultKey)
        defer {
            if let originalLegacy { defaults.set(originalLegacy, forKey: legacyKey) }
            else { defaults.removeObject(forKey: legacyKey) }
            if let originalDefault { defaults.set(originalDefault, forKey: defaultKey) }
            else { defaults.removeObject(forKey: defaultKey) }
        }

        let progress = PlaybackProgress(
            id: "legacy-movie",
            title: "Legacy movie",
            position: 25,
            duration: 90,
            updatedAt: Date()
        )
        defaults.set(try JSONEncoder().encode([progress.id: progress]), forKey: legacyKey)
        defaults.removeObject(forKey: defaultKey)

        XCTAssertEqual(WatchProgressStore.load(profileID: "default")[progress.id], progress)
        XCTAssertNotNil(defaults.data(forKey: defaultKey))
    }
}
