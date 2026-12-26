package com.drift.iptvplayer.data.repo

import com.drift.iptvplayer.data.Channel

data class PlaylistSnapshot(
    val channels: List<Channel>,
    /** EPG programmes, when the source provides them (Xtream's xmltv.php). Best-effort. */
    val programmes: List<com.drift.iptvplayer.data.db.ProgrammeEntity> = emptyList(),
    val etag: String? = null,
    val lastModified: String? = null,
    val notModified: Boolean = false,
)

/** What a running import has done so far, for the first-run loading screen. */
data class ImportProgress(
    val stage: Stage,
    val count: Int,
    val bytesRead: Long = 0,
    val totalBytes: Long? = null,
) {
    enum class Stage { Downloading, Live, Movies, Series, Saving }

    val fraction: Float?
        get() {
            val total = totalBytes ?: return null
            if (total <= 0L) return null
            return (bytesRead.toDouble() / total.toDouble()).toFloat().coerceIn(0f, 1f)
        }
}

interface PlaylistRepository {
    suspend fun fetch(
        etag: String?,
        lastModified: String?,
        onProgress: (ImportProgress) -> Unit = {},
    ): PlaylistSnapshot

    /** Only the EPG, for channels whose key is in [epgKeys]; null when the source has none. */
    suspend fun fetchProgrammes(epgKeys: Set<String>): List<com.drift.iptvplayer.data.db.ProgrammeEntity>? = null
}
