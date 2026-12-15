package com.drift.iptvplayer.player

import androidx.media3.common.PlaybackException

/**
 * Retries only errors that can plausibly recover without changing the source.
 * Invalid URLs, unsupported content, permission errors and permanent HTTP responses
 * are surfaced immediately. Retryable upstream responses (408, 425, 429 and 5xx)
 * receive the same bounded retry treatment as transient network failures.
 */
internal object PlaybackRetryPolicy {
    const val MAX_ATTEMPTS = 3
    const val STABLE_PLAYBACK_RESET_MS = 10_000L
    private const val BASE_DELAY_MS = 1_500L

    /** Retry budget is reset only after uninterrupted playback reaches the stability window. */
    fun shouldResetRetryBudget(afterContinuousPlaybackMs: Long): Boolean =
        afterContinuousPlaybackMs >= STABLE_PLAYBACK_RESET_MS

    fun shouldRetry(errorCode: Int, httpResponseCode: Int? = null): Boolean {
        val transientNetworkFailure =
            errorCode == PlaybackException.ERROR_CODE_IO_UNSPECIFIED ||
                errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED ||
                errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT
        val transientHttpFailure =
            errorCode == PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS &&
                httpResponseCode != null &&
                (httpResponseCode in setOf(408, 425, 429) || httpResponseCode in 500..599)
        return transientNetworkFailure || transientHttpFailure
    }

    /** Linear bounded backoff: 1.5s, 3s, 4.5s. */
    fun delayMs(attempt: Int): Long = BASE_DELAY_MS * attempt.coerceIn(1, MAX_ATTEMPTS)
}
