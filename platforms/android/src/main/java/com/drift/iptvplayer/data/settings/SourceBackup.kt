package com.drift.iptvplayer.data.settings

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

@Serializable
data class SourceBackupRecord(
    val name: String,
    val type: String,
    val playlistUrl: String? = null,
    val host: String? = null,
    val username: String? = null,
    val xmltvUrl: String? = null,
)

@Serializable
data class SourceBackupDocument(
    val format: String,
    val version: Int,
    val sources: List<SourceBackupRecord> = emptyList(),
)

object SourceBackup {
    const val FORMAT = "drift-source-backup"
    const val VERSION = 1
    private val json = Json { ignoreUnknownKeys = true; prettyPrint = true }

    fun serialize(playlists: List<SavedPlaylist>): String {
        val sources = playlists.take(SettingsStore.MAX_PLAYLISTS).mapNotNull { playlist ->
            when (val config = playlist.config) {
                is SourceConfig.M3u -> SourceBackupRecord(
                    name = playlist.name,
                    type = "m3u",
                    playlistUrl = config.url,
                )
                is SourceConfig.Xtream -> SourceBackupRecord(
                    name = playlist.name,
                    type = "xtream",
                    host = config.host,
                    username = config.username,
                )
                is SourceConfig.M3uFile -> null
            }
        }
        return json.encodeToString(SourceBackupDocument(FORMAT, VERSION, sources))
    }

    fun parse(raw: String): List<SourceBackupRecord> {
        val document = runCatching { json.decodeFromString<SourceBackupDocument>(raw) }.getOrNull() ?: return emptyList()
        if (document.format != FORMAT || document.version != VERSION) return emptyList()
        return document.sources.mapNotNull { record ->
            val name = record.name.trim()
            if (name.isEmpty() || name.length > 80) return@mapNotNull null
            when (record.type) {
                "m3u" -> record.playlistUrl?.trim()?.takeIf { it.isNotEmpty() }?.let {
                    record.copy(name = name, playlistUrl = it)
                }
                "xtream" -> {
                    val host = record.host?.trim().orEmpty()
                    val username = record.username?.trim().orEmpty()
                    if (host.isEmpty() || username.isEmpty()) null
                    else record.copy(name = name, host = host, username = username)
                }
                else -> null
            }
        }.take(SettingsStore.MAX_PLAYLISTS)
    }
}
