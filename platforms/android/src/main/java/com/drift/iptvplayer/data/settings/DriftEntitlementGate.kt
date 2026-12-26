package com.drift.iptvplayer.data.settings

data class DriftEntitlementSnapshot(
    val type: String,
    val active: Boolean,
    val expiresAt: String?,
)

/**
 * Playback is gated only after this installation can check a verified snapshot.
 * Unconfigured builds cannot check entitlement, so local playback stays available.
 * Playlists are never deleted by this check.
 */
object DriftEntitlementGate {
    fun playbackAllowed(
        licensingConfigured: Boolean,
        snapshot: DriftEntitlementSnapshot?,
        nowMs: Long = System.currentTimeMillis(),
    ): Boolean {
        if (!licensingConfigured) return true
        if (snapshot == null) return true
        if (!snapshot.active) return false
        val expiresAt = snapshot.expiresAt?.takeIf { it.isNotBlank() } ?: return true
        val expiryMs = runCatching { java.time.Instant.parse(expiresAt).toEpochMilli() }.getOrNull()
            ?: return true
        return expiryMs > nowMs
    }
}
