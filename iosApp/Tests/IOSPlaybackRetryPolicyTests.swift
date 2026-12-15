import XCTest
@testable import DRIFT

final class IOSPlaybackRetryPolicyTests: XCTestCase {
    func testRetryBudgetIsBounded() {
        XCTAssertEqual(IOSPlaybackRetryPolicy.maximumAttempts, 2)
    }

    func testRetryDelayUsesIncreasingBoundedBackoff() {
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 1), 1_500_000_000)
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 2), 3_000_000_000)
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 0), 1_500_000_000)
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 9), 3_000_000_000)
    }
}
