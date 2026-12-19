import Foundation

/// Bounded retry policy for transient AVPlayer interruptions.
enum IOSPlaybackRetryPolicy {
    static let maximumAttempts = 3

    /// AVPlayer can fail for reasons unrelated to connectivity (for example, an
    /// unsupported media format). Only retry errors that identify a transient
    /// URL-loading/network failure; surface decoding and configuration errors.
    static func shouldRetry(error: Error?) -> Bool {
        guard let error else { return false }
        var current: NSError? = error as NSError
        var visited = Set<ObjectIdentifier>()
        let retryableCodes: Set<Int> = [
            URLError.timedOut.rawValue,
            URLError.cannotFindHost.rawValue,
            URLError.cannotConnectToHost.rawValue,
            URLError.networkConnectionLost.rawValue,
            URLError.notConnectedToInternet.rawValue,
            URLError.dnsLookupFailed.rawValue
        ]

        while let candidate = current {
            let identity = ObjectIdentifier(candidate)
            guard visited.insert(identity).inserted else { break }
            if candidate.domain == NSURLErrorDomain {
                return retryableCodes.contains(candidate.code)
            }
            current = candidate.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return false
    }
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
