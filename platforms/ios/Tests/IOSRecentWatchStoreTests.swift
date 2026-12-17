import XCTest
@testable import DRIFT

final class IOSRecentWatchStoreTests: XCTestCase {
    func testRecentHistoryIsOrderedProfileAndPlaylistScopedAndStoresOnlyHashes() throws {
        let profileID = "test-recent-watch-\(UUID().uuidString)"
        let defaults = UserDefaults.standard
        let storageKey = "drift.ios.recent-watch.v1.\(profileID)"
        defer { IOSRecentWatchStore.delete(profileID: profileID) }

        let first = Date(timeIntervalSince1970: 100)
        let second = Date(timeIntervalSince1970: 200)
        let third = Date(timeIntervalSince1970: 300)
        IOSRecentWatchStore.record(
            channelID: "private-provider-channel-id",
            playlistID: "playlist-a",
            profileID: profileID,
            now: first
        )
        IOSRecentWatchStore.record(
            channelID: "movie-2",
            playlistID: "playlist-a",
            profileID: profileID,
            now: second
        )
        let refreshed = IOSRecentWatchStore.record(
            channelID: "private-provider-channel-id",
            playlistID: "playlist-a",
            profileID: profileID,
            now: third
        )

        XCTAssertEqual(refreshed.count, 2)
        XCTAssertEqual(refreshed.first?.id, IOSRecentWatchStore.itemKey(
            channelID: "private-provider-channel-id",
            playlistID: "playlist-a"
        ))
        XCTAssertEqual(refreshed.first?.watchedAt, third)
        XCTAssertNotEqual(
            IOSRecentWatchStore.itemKey(channelID: "movie-2", playlistID: "playlist-a"),
            IOSRecentWatchStore.itemKey(channelID: "movie-2", playlistID: "playlist-b")
        )
        XCTAssertTrue(IOSRecentWatchStore.load(profileID: "other-\(profileID)").isEmpty)

        let stored = try XCTUnwrap(defaults.data(forKey: storageKey))
        let serialized = try XCTUnwrap(String(data: stored, encoding: .utf8))
        XCTAssertFalse(serialized.contains("private-provider-channel-id"))
        XCTAssertFalse(serialized.contains("playlist-a"))
    }

    func testHistoryIsCappedAndDeletedWithProfile() {
        let profileID = "test-recent-watch-cap-\(UUID().uuidString)"
        defer { IOSRecentWatchStore.delete(profileID: profileID) }

        for index in 0..<60 {
            IOSRecentWatchStore.record(
                channelID: "channel-\(index)",
                playlistID: "playlist",
                profileID: profileID,
                now: Date(timeIntervalSince1970: TimeInterval(index))
            )
        }

        let entries = IOSRecentWatchStore.load(profileID: profileID)
        XCTAssertEqual(entries.count, 50)
        XCTAssertEqual(entries.first?.watchedAt, Date(timeIntervalSince1970: 59))

        IOSRecentWatchStore.delete(profileID: profileID)
        XCTAssertTrue(IOSRecentWatchStore.load(profileID: profileID).isEmpty)
    }
}
