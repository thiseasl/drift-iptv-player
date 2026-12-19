import XCTest
@testable import DRIFT

final class IOSPlaybackRetryPolicyTests: XCTestCase {
    func testRetryBudgetIsBounded() {
        XCTAssertEqual(IOSPlaybackRetryPolicy.maximumAttempts, 3)
    }

    func testRetryDelayUsesIncreasingBoundedBackoff() {
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 1), 1_500_000_000)
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 2), 3_000_000_000)
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 0), 1_500_000_000)
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 3), 4_500_000_000)
        XCTAssertEqual(IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: 9), 4_500_000_000)
    }

    func testRetryBudgetOnlyResetsAfterTenSecondsOfStablePlayback() {
        XCTAssertFalse(
            IOSPlaybackRetryPolicy.shouldResetRetryBudget(
                afterContinuousPlaybackNanoseconds: 9_999_999_999
            )
        )
        XCTAssertTrue(
            IOSPlaybackRetryPolicy.shouldResetRetryBudget(
                afterContinuousPlaybackNanoseconds: IOSPlaybackRetryPolicy.stablePlaybackResetNanoseconds
            )
        )
        XCTAssertTrue(
            IOSPlaybackRetryPolicy.shouldResetRetryBudget(afterContinuousPlaybackNanoseconds: 15_000_000_000)
        )
    }
}
