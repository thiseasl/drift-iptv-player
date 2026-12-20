import Foundation

/// Bounded retry policy for transient AVPlayer interruptions on Apple TV.
enum TVPlaybackRetryPolicy {
    static let maximumAttempts = 3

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
        baseDelayNanoseconds * UInt64(max(1, min(attempt, maximumAttempts)))
    }
}
