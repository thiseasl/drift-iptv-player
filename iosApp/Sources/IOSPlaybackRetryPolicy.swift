import Foundation

/// Bounded retry policy for transient AVPlayer interruptions.
enum IOSPlaybackRetryPolicy {
    static let maximumAttempts = 2
    private static let baseDelayNanoseconds: UInt64 = 1_500_000_000

    static func delayNanoseconds(forAttempt attempt: Int) -> UInt64 {
        baseDelayNanoseconds * UInt64(attempt.clamped(to: 1...maximumAttempts))
    }
}

private extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
