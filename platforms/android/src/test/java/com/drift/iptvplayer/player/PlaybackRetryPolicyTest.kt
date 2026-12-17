package com.drift.iptvplayer.player

import androidx.media3.common.PlaybackException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PlaybackRetryPolicyTest {

    @Test
    fun retriesOnlyTransientNetworkFailures() {
        assertTrue(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_UNSPECIFIED))
        assertTrue(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED))
        assertTrue(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT))
    }

    @Test
    fun doesNotRetryPermanentOrConfigurationFailures() {
        assertFalse(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS))
        assertFalse(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_INVALID_HTTP_CONTENT_TYPE))
        assertFalse(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_FILE_NOT_FOUND))
        assertFalse(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_NO_PERMISSION))
    }

    @Test
    fun retriesOnlyTransientHttpResponses() {
        listOf(408, 425, 429, 500, 502, 503, 504).forEach { status ->
            assertTrue(PlaybackRetryPolicy.shouldRetry(
                PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS,
                status,
            ))
        }
        listOf(400, 401, 403, 404, 410).forEach { status ->
            assertFalse(PlaybackRetryPolicy.shouldRetry(
                PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS,
                status,
            ))
        }
        assertFalse(PlaybackRetryPolicy.shouldRetry(PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS))
    }

    @Test
    fun retryDelayIncreasesAndIsBounded() {
        assertEquals(1_500L, PlaybackRetryPolicy.delayMs(1))
        assertEquals(3_000L, PlaybackRetryPolicy.delayMs(2))
        assertEquals(4_500L, PlaybackRetryPolicy.delayMs(3))
        assertEquals(1_500L, PlaybackRetryPolicy.delayMs(0))
        assertEquals(4_500L, PlaybackRetryPolicy.delayMs(9))
    }

    @Test
    fun retryBudgetResetsOnlyAtOrAfterStablePlaybackWindow() {
        assertFalse(PlaybackRetryPolicy.shouldResetRetryBudget(9_999L))
        assertTrue(PlaybackRetryPolicy.shouldResetRetryBudget(10_000L))
        assertTrue(PlaybackRetryPolicy.shouldResetRetryBudget(15_000L))
        assertFalse(PlaybackRetryPolicy.shouldResetRetryBudget(0L))
    }

    @Test
    fun retryBudgetIsThreeAttemptsAndRequiresStablePlaybackBeforeReset() {
        assertEquals(3, PlaybackRetryPolicy.MAX_ATTEMPTS)
        assertEquals(10_000L, PlaybackRetryPolicy.STABLE_PLAYBACK_RESET_MS)
    }
}
