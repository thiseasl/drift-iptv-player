package com.drift.iptvplayer.data.repo

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CancellableResultTest {

    @Test
    fun `captures ordinary failures as Result failure`() = runTest {
        val failure = IllegalStateException("provider unavailable")

        val result = runCatchingCancellable<Int> { throw failure }

        assertEquals(failure, result.exceptionOrNull())
    }

    @Test
    fun `propagates coroutine cancellation`() = runTest {
        val task = async {
            runCatchingCancellable {
                kotlinx.coroutines.awaitCancellation()
            }
        }

        task.cancelAndJoin()

        assertTrue(task.isCancelled)
    }

    @Test
    fun `does not wrap cancellation as a result failure`() = runTest {
        val cancellation = CancellationException("cancelled")

        val task = async {
            runCatchingCancellable<Int> { throw cancellation }
        }

        task.cancelAndJoin()
        assertTrue(task.isCancelled)
    }
}
