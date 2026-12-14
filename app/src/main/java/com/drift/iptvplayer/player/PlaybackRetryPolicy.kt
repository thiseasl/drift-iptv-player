package com.drift.iptvplayer.player

import androidx.media3.common.PlaybackException

/**
 * Retries only errors that can plausibly recover without changing the source.
 * Invalid URLs, unsupported content, HTTP failures and permission errors are
 * surfaced immediately instead of wasting time retrying a permanently bad stream.
 */
internal object PlaybackRetryPolicy {
    const val MAX_ATTEMPTS = 3
    private const val BASE_DELAY_MS = 1_500L

    fun shouldRetry(errorCode: Int): Boolean = errorCode == PlaybackException.ERROR_CODE_IO_UNSPECIFIED ||
        errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED ||
        errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT

    /** Linear bounded backoff: 1.5s, 3s, 4.5s. */
    fun delayMs(attempt: Int): Long = BASE_DELAY_MS * attempt.coerceIn(1, MAX_ATTEMPTS)
}
