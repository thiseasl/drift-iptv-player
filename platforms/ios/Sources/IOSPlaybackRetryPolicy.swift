import Foundation

/// Bounded retry policy for transient AVPlayer interruptions.
enum IOSPlaybackRetryPolicy {
    static let maximumAttempts = 3
    static let stablePlaybackResetNanoseconds: UInt64 = 10_000_000_000
    private static let baseDelayNanoseconds: UInt64 = 1_500_000_000

    static func delayNanoseconds(forAttempt attempt: Int) -> UInt64 {
        baseDelayNanoseconds * UInt64(attempt.clamped(to: 1...maximumAttempts))
    }

    /// A short-lived PLAYING transition is not enough to forgive prior failures.
    static func shouldResetRetryBudget(afterContinuousPlaybackNanoseconds elapsed: UInt64) -> Bool {
        elapsed >= stablePlaybackResetNanoseconds
    }
}

private extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
