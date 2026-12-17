import XCTest
@testable import DRIFTmacOSCore

final class MacLibraryStoreTests: XCTestCase {
    func testProfileLibraryIsolation() {
        let defaults = UserDefaults(suiteName: "MacLibraryStoreTests.\(UUID().uuidString)")!
        let store = MacLibraryStore(defaults: defaults)

        store.setFavourite(true, id: "channel-1", profileID: "adult")
        store.recordRecentlyWatched(id: "channel-1", profileID: "adult")

        XCTAssertTrue(store.favouriteIDs(profileID: "adult").contains("channel-1"))
        XCTAssertFalse(store.favouriteIDs(profileID: "kids").contains("channel-1"))
        XCTAssertEqual(store.recentlyWatched(profileID: "kids"), [])
        XCTAssertEqual(store.recentlyWatched(profileID: "adult"), ["channel-1"])
    }

    func testProgressValidationAndResumeCandidate() {
        let defaults = UserDefaults(suiteName: "MacLibraryStoreTests.\(UUID().uuidString)")!
        let store = MacLibraryStore(defaults: defaults)

        store.saveWatchProgress(id: "movie", seconds: 120, duration: 3600, profileID: "adult")
        store.saveWatchProgress(id: "invalid", seconds: .infinity, duration: 100, profileID: "adult")

        let progress = store.watchProgress(profileID: "adult")
        XCTAssertEqual(progress["movie"]?.seconds, 120)
        XCTAssertTrue(progress["movie"]?.isResumeCandidate == true)
        XCTAssertNil(progress["invalid"])
    }
}
