import XCTest
@testable import DRIFT

final class IOSPlaylistLoadLimitsTests: XCTestCase {
    func testAcceptsPlaylistAtMaximumSize() {
        XCTAssertNoThrow(try PlaylistLoadLimits.validateSize(PlaylistLoadLimits.maximumFileSizeBytes))
    }

    func testRejectsPlaylistLargerThanMaximumSize() {
        XCTAssertThrowsError(
            try PlaylistLoadLimits.validateSize(PlaylistLoadLimits.maximumFileSizeBytes + 1)
        ) { error in
            XCTAssertEqual((error as? PlaylistLoadError)?.errorDescription, PlaylistLoadError.fileTooLarge.errorDescription)
        }
    }

    func testRejectsNegativeFileSize() {
        XCTAssertThrowsError(try PlaylistLoadLimits.validateSize(-1)) { error in
            XCTAssertEqual(error as? PlaylistLoadError, .fileTooLarge)
        }
    }
}
