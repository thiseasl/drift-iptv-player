package com.drift.iptvplayer.data.settings

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant

class DriftEntitlementGateTest {
    @Test
    fun unconfiguredBuildsKeepLocalPlayback() {
        assertTrue(
            DriftEntitlementGate.playbackAllowed(
                licensingConfigured = false,
                snapshot = DriftEntitlementSnapshot("FREE", active = false, expiresAt = null),
            ),
        )
    }

    @Test
    fun expiredTrialRequiresActivationWithoutDroppingTheCheck() {
        val expired = Instant.parse("2026-01-01T00:00:00Z").toString()
        assertFalse(
            DriftEntitlementGate.playbackAllowed(
                licensingConfigured = true,
                snapshot = DriftEntitlementSnapshot("FREE_TRIAL", active = true, expiresAt = expired),
                nowMs = Instant.parse("2026-01-02T00:00:00Z").toEpochMilli(),
            ),
        )
    }

    @Test
    fun missingSnapshotAllowsPlaybackUntilACheckSucceeds() {
        assertTrue(DriftEntitlementGate.playbackAllowed(licensingConfigured = true, snapshot = null))
    }
}
