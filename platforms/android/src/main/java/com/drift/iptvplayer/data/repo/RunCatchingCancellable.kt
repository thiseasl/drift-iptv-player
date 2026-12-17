package com.drift.iptvplayer.data.repo

import kotlinx.coroutines.CancellationException

/**
 * Like [runCatching], but never converts coroutine cancellation into an ordinary failure.
 *
 * Best-effort repository operations may recover from provider/data errors, but cancellation
 * must still propagate so WorkManager, lifecycle and caller jobs can stop promptly.
 */
internal suspend inline fun <T> runCatchingCancellable(
    crossinline block: suspend () -> T,
): Result<T> = try {
    Result.success(block())
} catch (cancelled: CancellationException) {
    throw cancelled
} catch (error: Throwable) {
    Result.failure(error)
}
