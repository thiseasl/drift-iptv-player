package com.drift.iptvplayer.data.settings

import kotlinx.serialization.Serializable

@Serializable
sealed interface SourceConfig {
    @Serializable
    data class M3u(val url: String) : SourceConfig

    @Serializable
    data class M3uFile(val fileName: String, val displayName: String) : SourceConfig

    @Serializable
    data class Xtream(val host: String, val username: String, val password: String) : SourceConfig
}

@Serializable
data class SavedPlaylist(
    val id: String,
    val name: String,
    val config: SourceConfig,
    val expiresAtMs: Long? = null,
)
