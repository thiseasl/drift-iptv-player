import XCTest
@testable import DRIFT

final class IOSPlaybackRetryPolicyTests: XCTestCase {
    func testRetriesOnlyTransientURLLoadingErrors() {
        let retryable: [URLError.Code] = [
            .timedOut, .cannotFindHost, .cannotConnectToHost,
            .networkConnectionLost, .notConnectedToInternet, .dnsLookupFailed
        ]
        for code in retryable {
            XCTAssertTrue(
                IOSPlaybackRetryPolicy.shouldRetry(error: URLError(code)),
                "Expected \(code) to be retryable"
            )
        }
    }

    func testDoesNotRetryUnsupportedMediaOrOtherPermanentErrors() {
        XCTAssertFalse(IOSPlaybackRetryPolicy.shouldRetry(error: nil))
        XCTAssertFalse(IOSPlaybackRetryPolicy.shouldRetry(error: URLError(.unsupportedURL)))
        XCTAssertFalse(IOSPlaybackRetryPolicy.shouldRetry(error: URLError(.badURL)))
        XCTAssertFalse(IOSPlaybackRetryPolicy.shouldRetry(error: NSError(domain: "AVFoundationErrorDomain", code: -11828)))
    }

    func testFindsTransientNetworkErrorWrappedByPlaybackError() {
        let underlying = NSError(domain: NSURLErrorDomain, code: URLError.timedOut.rawValue)
        let wrapped = NSError(
            domain: "AVFoundationErrorDomain",
            code: -11800,
            userInfo: [NSUnderlyingErrorKey: underlying]
        )
        XCTAssertTrue(IOSPlaybackRetryPolicy.shouldRetry(error: wrapped))
    }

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
