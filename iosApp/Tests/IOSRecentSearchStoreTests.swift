import XCTest
@testable import DRIFT

final class IOSRecentSearchStoreTests: XCTestCase {
    func testSearchesAreDeduplicatedAndCappedPerProfile() {
        let profileID = "recent-\\(UUID().uuidString)"
        defer { IOSRecentSearchStore.clear(profileID: profileID) }

        IOSRecentSearchStore.push("Drama", profileID: profileID)
        IOSRecentSearchStore.push("Movies", profileID: profileID)
        IOSRecentSearchStore.push("drama", profileID: profileID)
        XCTAssertEqual(IOSRecentSearchStore.load(profileID: profileID), ["drama", "Movies"])

        for index in 1...8 {
            IOSRecentSearchStore.push("Query \\(index)", profileID: profileID)
        }
        XCTAssertEqual(IOSRecentSearchStore.load(profileID: profileID).count, IOSRecentSearchStore.maximumSearches)
        XCTAssertEqual(IOSRecentSearchStore.load(profileID: profileID).first, "Query 8")
    }

    func testSearchHistoryIsIsolatedAndCanBeClearedPerProfile() {
        let first = "recent-first-\\(UUID().uuidString)"
        let second = "recent-second-\\(UUID().uuidString)"
        defer {
            IOSRecentSearchStore.clear(profileID: first)
            IOSRecentSearchStore.clear(profileID: second)
        }

        IOSRecentSearchStore.push("Comedy", profileID: first)
        XCTAssertEqual(IOSRecentSearchStore.load(profileID: first), ["Comedy"])
        XCTAssertTrue(IOSRecentSearchStore.load(profileID: second).isEmpty)

        IOSRecentSearchStore.clear(profileID: first)
        XCTAssertTrue(IOSRecentSearchStore.load(profileID: first).isEmpty)
    }
}
