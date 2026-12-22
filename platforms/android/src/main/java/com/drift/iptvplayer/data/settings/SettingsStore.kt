package com.drift.iptvplayer.data.settings

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import java.util.UUID

private val Context.dataStore by preferencesDataStore(name = "settings")

class SettingsStore(private val context: Context) {

    private val playlistJson = Json { ignoreUnknownKeys = true }
    private val secretStorage = SecretStorage()

    init { CoroutineScope(SupervisorJob() + Dispatchers.IO).launch { migratePlaintextSecrets() } }

    val savedPlaylists: Flow<List<SavedPlaylist>> = context.dataStore.data.map(::readPlaylists)
    val activePlaylistId: Flow<String?> = context.dataStore.data.map { it[ACTIVE_PLAYLIST_ID] }

    val sourceConfig: Flow<SourceConfig?> = context.dataStore.data.map { prefs ->
        activePlaylist(prefs)?.config ?: legacySource(prefs)
    }

    val playlistEtag: Flow<String?> = context.dataStore.data.map { it[PLAYLIST_ETAG] }
    val playlistLastModified: Flow<String?> = context.dataStore.data.map { it[PLAYLIST_LAST_MODIFIED] }
    val manualPlaylistExpiresAt: Flow<Long?> = context.dataStore.data.map { prefs ->
        activePlaylist(prefs)?.expiresAtMs ?: prefs[PLAYLIST_EXPIRES_AT]
    }

    /**
     * Currently-active profile. Defaults to the built-in "default" profile seeded by
     * the database; anything the app reads before the user has picked a different profile
     * points at that one, so behaviour is identical to the pre-profile build.
     */
    val activeProfileId: Flow<String> =
        context.dataStore.data.map { it[ACTIVE_PROFILE_ID] ?: DEFAULT_PROFILE_ID }

    suspend fun setActiveProfile(id: String) {
        context.dataStore.edit { prefs -> prefs[ACTIVE_PROFILE_ID] = id }
    }

    /**
     * Per-profile last-watched channel id. Each profile gets its own key so switching
     * profiles instantly swaps the hero banner without a single read of the others'
     * history. Returns null for profiles that have never played anything.
     */
    fun lastWatchedChannelId(profileId: String): Flow<String?> =
        context.dataStore.data.map { it[lastWatchedKey(profileId)] }

    suspend fun setLastWatched(profileId: String, channelId: String) {
        context.dataStore.edit { prefs -> prefs[lastWatchedKey(profileId)] = channelId }
    }

    /**
     * Per-profile recent search queries, newest first, capped to RECENT_SEARCHES_MAX.
     * Stored as a single \n-separated string — DataStore Preferences has no list
     * primitive and Proto DataStore would be overkill for five strings per profile.
     */
    fun recentSearches(profileId: String): Flow<List<String>> =
        context.dataStore.data.map { prefs ->
            prefs[recentSearchesKey(profileId)]
                ?.split('\n')
                ?.filter { it.isNotBlank() }
                ?: emptyList()
        }

    suspend fun pushRecentSearch(profileId: String, query: String) {
        val q = query.trim()
        if (q.isBlank()) return
        val key = recentSearchesKey(profileId)
        context.dataStore.edit { prefs ->
            val existing = prefs[key]
                ?.split('\n')
                ?.filter { it.isNotBlank() && !it.equals(q, ignoreCase = true) }
                ?: emptyList()
            prefs[key] = (listOf(q) + existing).take(RECENT_SEARCHES_MAX).joinToString("\n")
        }
    }

    suspend fun clearRecentSearches(profileId: String) {
        context.dataStore.edit { prefs -> prefs.remove(recentSearchesKey(profileId)) }
    }

    /** Drop every per-profile key when a profile is deleted — no orphan prefs. */
    suspend fun wipeProfilePrefs(profileId: String) {
        context.dataStore.edit { prefs ->
            prefs.remove(lastWatchedKey(profileId))
            prefs.remove(recentSearchesKey(profileId))
        }
    }

    private fun lastWatchedKey(profileId: String) =
        stringPreferencesKey("last_watched_id::$profileId")

    private fun recentSearchesKey(profileId: String) =
        stringPreferencesKey("recent_searches::$profileId")

    /** Epoch millis of the last successful catalogue refresh. 0 = never. */
    val lastRefreshSuccessAt: Flow<Long> = context.dataStore.data.map { it[LAST_REFRESH_AT] ?: 0L }

    suspend fun markRefreshSuccess(nowMs: Long = System.currentTimeMillis()) {
        context.dataStore.edit { prefs -> prefs[LAST_REFRESH_AT] = nowMs }
    }

    val lastEpgRefreshAt: Flow<Long> = context.dataStore.data.map { it[LAST_EPG_REFRESH_AT] ?: 0L }

    suspend fun markEpgRefresh(nowMs: Long = System.currentTimeMillis()) {
        context.dataStore.edit { prefs -> prefs[LAST_EPG_REFRESH_AT] = nowMs }
    }

    /** Version of the catalogue format stored in Room; below the app's version forces a full reload. */
    val catalogueVersion: Flow<Int> = context.dataStore.data.map { it[CATALOGUE_VERSION] ?: 0 }

    suspend fun setCatalogueVersion(version: Int) {
        context.dataStore.edit { prefs -> prefs[CATALOGUE_VERSION] = version }
    }

    /**
     * Epoch millis of the last time the user picked a profile (cold start picker or the
     * "Wisselen van profiel" shortcut). Used to gate the cold-start profile picker —
     * within [PROFILE_SESSION_WINDOW_MS] of the last pick the picker is skipped and the
     * app boots straight into Channels.
     */
    val lastProfileSessionAt: Flow<Long> =
        context.dataStore.data.map { it[LAST_PROFILE_SESSION_AT] ?: 0L }

    suspend fun setLastProfileSessionAt(nowMs: Long = System.currentTimeMillis()) {
        context.dataStore.edit { prefs -> prefs[LAST_PROFILE_SESSION_AT] = nowMs }
    }

    /**
     * Automatic nightly refresh. Disabled by default so we don't silently burn the user's
     * bandwidth if they never open Instellingen. Hour is 0..23 in local time; minutes are
     * always :00 — a single knob is enough and avoids a fiddly minute-picker on the remote.
     */
    val autoRefreshEnabled: Flow<Boolean> =
        context.dataStore.data.map { it[AUTO_REFRESH_ENABLED] ?: false }

    val autoRefreshHour: Flow<Int> =
        context.dataStore.data.map { (it[AUTO_REFRESH_HOUR] ?: DEFAULT_AUTO_REFRESH_HOUR).coerceIn(0, 23) }

    /** Hero trailers start by themselves after a short idle; users on slow boxes can opt out. */
    val trailersAutoplay: Flow<Boolean> =
        context.dataStore.data.map { it[TRAILERS_AUTOPLAY] ?: true }

    suspend fun setTrailersAutoplay(enabled: Boolean) {
        context.dataStore.edit { prefs -> prefs[TRAILERS_AUTOPLAY] = enabled }
    }

    /** True when a Kids Mode PIN is stored. The raw PIN is never exposed to the UI. */
    val parentalPinSet: Flow<Boolean> = context.dataStore.data.map { prefs ->
        !prefs[PARENTAL_PIN_HASH].isNullOrBlank() ||
            !prefs[PARENTAL_PIN_ENCRYPTED].isNullOrBlank() ||
            !prefs[PARENTAL_PIN].isNullOrBlank()
    }

    suspend fun setParentalPin(pin: String) {
        context.dataStore.edit { prefs ->
            if (pin.isBlank()) {
                prefs.remove(PARENTAL_PIN_HASH)
                prefs.remove(PARENTAL_PIN_ENCRYPTED)
            } else if (ParentalPinHasher.isValidNewPin(pin)) {
                prefs[PARENTAL_PIN_HASH] = ParentalPinHasher.createRecord(pin)
                prefs.remove(PARENTAL_PIN_ENCRYPTED)
            }
            prefs.remove(PARENTAL_PIN)
        }
    }

    suspend fun verifyParentalPin(pin: String): Boolean {
        val prefs = context.dataStore.data.first()
        val hashed = prefs[PARENTAL_PIN_HASH]
        if (!hashed.isNullOrBlank()) return ParentalPinHasher.verify(pin, hashed)
        val legacy = prefs[PARENTAL_PIN_ENCRYPTED]?.let(secretStorage::decrypt) ?: prefs[PARENTAL_PIN].orEmpty()
        if (legacy.isEmpty() || pin != legacy) return false
        if (ParentalPinHasher.isValidNewPin(legacy)) {
            context.dataStore.edit { stored ->
                stored[PARENTAL_PIN_HASH] = ParentalPinHasher.createRecord(legacy)
                stored.remove(PARENTAL_PIN_ENCRYPTED)
                stored.remove(PARENTAL_PIN)
            }
        }
        return true
    }

    /** Tunneled playback: the video hardware keeps audio and video in sync. */
    val hardwareAvSync: Flow<Boolean> =
        context.dataStore.data.map { it[HARDWARE_AV_SYNC] ?: true }

    suspend fun setHardwareAvSync(enabled: Boolean) {
        context.dataStore.edit { prefs -> prefs[HARDWARE_AV_SYNC] = enabled }
    }

    /** Switch the display refresh rate to the stream's frame rate while playing. */
    val frameRateMatching: Flow<Boolean> =
        context.dataStore.data.map { it[FRAME_RATE_MATCHING] ?: true }

    suspend fun setFrameRateMatching(enabled: Boolean) {
        context.dataStore.edit { prefs -> prefs[FRAME_RATE_MATCHING] = enabled }
    }

    /** Player defaults. Aspect: "FIT" | "FILL" | "ZOOM". Languages: ISO 639-1, "" = no preference. */
    val playerAspect: Flow<String> = context.dataStore.data.map { it[PLAYER_ASPECT] ?: "FIT" }
    val preferredAudioLanguage: Flow<String> = context.dataStore.data.map { it[AUDIO_LANGUAGE] ?: "" }
    /** "" = no preference, "off" = subtitles off by default, else an ISO 639-1 code. */
    val preferredSubtitleLanguage: Flow<String> = context.dataStore.data.map { it[SUBTITLE_LANGUAGE] ?: "" }

    suspend fun setPlayerAspect(value: String) {
        context.dataStore.edit { prefs -> prefs[PLAYER_ASPECT] = value }
    }

    suspend fun setPreferredAudioLanguage(value: String) {
        context.dataStore.edit { prefs -> prefs[AUDIO_LANGUAGE] = value }
    }

    suspend fun setPreferredSubtitleLanguage(value: String) {
        context.dataStore.edit { prefs -> prefs[SUBTITLE_LANGUAGE] = value }
    }

    val uiLanguage: Flow<String> = context.dataStore.data.map { it[UI_LANGUAGE] ?: "en" }

    suspend fun setUiLanguage(value: String) {
        context.dataStore.edit { prefs -> prefs[UI_LANGUAGE] = value }
    }

    suspend fun setAutoRefreshEnabled(enabled: Boolean) {
        context.dataStore.edit { prefs -> prefs[AUTO_REFRESH_ENABLED] = enabled }
    }

    suspend fun setAutoRefreshHour(hour: Int) {
        context.dataStore.edit { prefs -> prefs[AUTO_REFRESH_HOUR] = hour.coerceIn(0, 23) }
    }

    /**
     * Comma-separated country/language codes matched against Xtream category prefixes
     * ("┃NL┃ …", "|UK| …"). Blank = keep the whole catalogue.
     */
    val categoryFilter: Flow<String> =
        context.dataStore.data.map { it[CATEGORY_FILTER] ?: DEFAULT_CATEGORY_FILTER }

    suspend fun setCategoryFilter(raw: String) {
        context.dataStore.edit { prefs ->
            prefs[CATEGORY_FILTER] = raw.trim()
            prefs.remove(PLAYLIST_ETAG); prefs.remove(PLAYLIST_LAST_MODIFIED)
        }
    }

    suspend fun saveM3u(url: String, expiresAtMs: Long? = null) {
        context.dataStore.edit { prefs ->
            saveActivePlaylist(prefs, SourceConfig.M3u(url.trim()), expiresAtMs)
        }
    }

    suspend fun saveM3uFile(fileName: String, displayName: String) {
        require(fileName.matches(Regex("[a-f0-9-]+\\.m3u8?"))) { "Invalid imported playlist file" }
        context.dataStore.edit { prefs ->
            saveActivePlaylist(prefs, SourceConfig.M3uFile(fileName, displayName.take(120)), null)
        }
    }

    suspend fun saveXtream(host: String, username: String, password: String, expiresAtMs: Long? = null) {
        context.dataStore.edit { prefs ->
            saveActivePlaylist(
                prefs,
                SourceConfig.Xtream(host.trim().trimEnd('/'), username.trim(), password),
                expiresAtMs,
            )
        }
    }

    /** Saves another source without replacing the active playlist. Supports at most three. */
    suspend fun addPlaylist(name: String, source: SourceConfig, expiresAtMs: Long? = null) {
        context.dataStore.edit { prefs ->
            val playlists = readPlaylists(prefs)
            require(playlists.size < MAX_PLAYLISTS) { "At most $MAX_PLAYLISTS playlists are supported" }
            val normalizedName = PlaylistNamePolicy.normalize(name, playlists.map { it.name })
            val normalizedSource = normalizeSource(source)
            val playlist = SavedPlaylist(UUID.randomUUID().toString(), normalizedName, normalizedSource, expiresAtMs)
            val updated = playlists + playlist
            writePlaylists(prefs, updated)
            prefs[ACTIVE_PLAYLIST_ID] = playlist.id
            applySource(prefs, playlist)
            clearPlaylistValidators(prefs)
        }
    }

    suspend fun selectPlaylist(id: String): Boolean {
        var selected = false
        context.dataStore.edit { prefs ->
            val playlist = readPlaylists(prefs).firstOrNull { it.id == id } ?: return@edit
            prefs[ACTIVE_PLAYLIST_ID] = playlist.id
            applySource(prefs, playlist)
            clearPlaylistValidators(prefs)
            selected = true
        }
        return selected
    }

    suspend fun renamePlaylist(id: String, name: String): Boolean {
        var renamed = false
        context.dataStore.edit { prefs ->
            val playlists = readPlaylists(prefs)
            if (playlists.none { it.id == id }) return@edit
            val normalizedName = PlaylistNamePolicy.normalize(
                name,
                playlists.filterNot { it.id == id }.map { it.name },
            )
            writePlaylists(prefs, playlists.map { playlist ->
                if (playlist.id == id) playlist.copy(name = normalizedName) else playlist
            })
            renamed = true
        }
        return renamed
    }

    /** Refuses to remove the last saved playlist. */
    suspend fun deletePlaylist(id: String): Boolean {
        var removed = false
        context.dataStore.edit { prefs ->
            val playlists = readPlaylists(prefs)
            if (playlists.size <= 1 || playlists.none { it.id == id }) return@edit
            val remaining = playlists.filterNot { it.id == id }
            val activeId = prefs[ACTIVE_PLAYLIST_ID] ?: playlists.first().id
            val active = if (activeId == id) remaining.first() else remaining.first { it.id == activeId }
            writePlaylists(prefs, remaining)
            prefs[ACTIVE_PLAYLIST_ID] = active.id
            applySource(prefs, active)
            clearPlaylistValidators(prefs)
            removed = true
        }
        return removed
    }

    private fun saveActivePlaylist(prefs: MutablePreferences, source: SourceConfig, expiresAtMs: Long?) {
        val normalized = normalizeSource(source)
        val currentList = readPlaylists(prefs)
        val activeId = prefs[ACTIVE_PLAYLIST_ID]
        val existing = currentList.firstOrNull { it.id == activeId } ?: currentList.firstOrNull()
        val active = SavedPlaylist(
            id = existing?.id ?: UUID.randomUUID().toString(),
            name = existing?.name ?: context.getString(com.drift.iptvplayer.R.string.settings_default_playlist),
            config = normalized,
            expiresAtMs = expiresAtMs,
        )
        val updated = if (existing == null) listOf(active) else currentList.map { if (it.id == active.id) active else it }
        writePlaylists(prefs, updated)
        prefs[ACTIVE_PLAYLIST_ID] = active.id
        applySource(prefs, active)
        clearPlaylistValidators(prefs)
    }

    private fun normalizeSource(source: SourceConfig): SourceConfig = when (source) {
        is SourceConfig.M3u -> SourceConfig.M3u(source.url.trim())
        is SourceConfig.M3uFile -> SourceConfig.M3uFile(source.fileName, source.displayName)
        is SourceConfig.Xtream -> SourceConfig.Xtream(source.host.trim().trimEnd('/'), source.username.trim(), source.password)
    }

    private fun readPlaylists(prefs: Preferences): List<SavedPlaylist> {
        val raw = prefs[PLAYLISTS_JSON_ENCRYPTED]?.let(secretStorage::decrypt) ?: prefs[PLAYLISTS_JSON]
        val stored = raw?.let { value -> runCatching { playlistJson.decodeFromString<List<SavedPlaylist>>(value) }.getOrNull() }.orEmpty().filter { it.id.isNotBlank() && it.name.isNotBlank() }
        if (stored.isNotEmpty()) return stored.take(MAX_PLAYLISTS)
        val legacy = legacySource(prefs) ?: return emptyList()
        return listOf(SavedPlaylist("legacy", context.getString(com.drift.iptvplayer.R.string.settings_default_playlist), legacy, prefs[PLAYLIST_EXPIRES_AT]))
    }

    private fun activePlaylist(prefs: Preferences): SavedPlaylist? {
        val playlists = readPlaylists(prefs)
        val id = prefs[ACTIVE_PLAYLIST_ID]
        return playlists.firstOrNull { it.id == id } ?: playlists.firstOrNull()
    }

    private fun legacySource(prefs: Preferences): SourceConfig? = when (prefs[TYPE]) {
        TYPE_M3U -> readSecret(prefs, M3U_URL_ENCRYPTED, M3U_URL)?.takeIf { it.isNotBlank() }?.let(SourceConfig::M3u)
        TYPE_XTREAM -> {
            val host = readSecret(prefs, XT_HOST_ENCRYPTED, XT_HOST)?.trim().orEmpty()
            val user = readSecret(prefs, XT_USER_ENCRYPTED, XT_USER).orEmpty()
            val pass = readSecret(prefs, XT_PASS_ENCRYPTED, XT_PASS).orEmpty()
            if (host.isNotBlank() && user.isNotBlank()) SourceConfig.Xtream(host, user, pass) else null
        }
        else -> null
    }

    private fun readSecret(prefs: Preferences, encrypted: Preferences.Key<String>, legacy: Preferences.Key<String>): String? = prefs[encrypted]?.let(secretStorage::decrypt) ?: prefs[legacy]

    private fun applySource(prefs: MutablePreferences, playlist: SavedPlaylist) {
        when (val source = playlist.config) {
            is SourceConfig.M3u -> {
                prefs[TYPE] = TYPE_M3U
                prefs[M3U_URL_ENCRYPTED] = secretStorage.encrypt(source.url)
                prefs.remove(M3U_URL)
                prefs.remove(XT_HOST); prefs.remove(XT_USER); prefs.remove(XT_PASS)
                prefs.remove(XT_HOST_ENCRYPTED); prefs.remove(XT_USER_ENCRYPTED); prefs.remove(XT_PASS_ENCRYPTED)
            }
            is SourceConfig.M3uFile -> {
                prefs[TYPE] = TYPE_M3U_FILE
                prefs.remove(M3U_URL); prefs.remove(M3U_URL_ENCRYPTED)
                prefs.remove(XT_HOST); prefs.remove(XT_USER); prefs.remove(XT_PASS)
                prefs.remove(XT_HOST_ENCRYPTED); prefs.remove(XT_USER_ENCRYPTED); prefs.remove(XT_PASS_ENCRYPTED)
            }
            is SourceConfig.Xtream -> {
                prefs[TYPE] = TYPE_XTREAM
                prefs[XT_HOST_ENCRYPTED] = secretStorage.encrypt(source.host)
                prefs.remove(XT_HOST)
                prefs[XT_USER_ENCRYPTED] = secretStorage.encrypt(source.username)
                prefs.remove(XT_USER)
                prefs[XT_PASS_ENCRYPTED] = secretStorage.encrypt(source.password)
                prefs.remove(XT_PASS)
                prefs.remove(M3U_URL)
                prefs.remove(M3U_URL_ENCRYPTED)
            }
        }
        if (playlist.expiresAtMs != null) prefs[PLAYLIST_EXPIRES_AT] = playlist.expiresAtMs
        else prefs.remove(PLAYLIST_EXPIRES_AT)
    }

    private fun writePlaylists(prefs: MutablePreferences, playlists: List<SavedPlaylist>) {
        prefs[PLAYLISTS_JSON_ENCRYPTED] = secretStorage.encrypt(playlistJson.encodeToString(playlists))
        prefs.remove(PLAYLISTS_JSON)
    }

    private suspend fun migratePlaintextSecrets() {
        context.dataStore.edit { prefs ->
            fun migrate(old: Preferences.Key<String>, encrypted: Preferences.Key<String>) {
                val value = prefs[old] ?: return
                if (prefs[encrypted] == null) prefs[encrypted] = secretStorage.encrypt(value)
                prefs.remove(old)
            }
            migrate(M3U_URL, M3U_URL_ENCRYPTED); migrate(XT_HOST, XT_HOST_ENCRYPTED)
            migrate(XT_USER, XT_USER_ENCRYPTED); migrate(XT_PASS, XT_PASS_ENCRYPTED)
            migrate(PARENTAL_PIN, PARENTAL_PIN_ENCRYPTED); migrate(PLAYLISTS_JSON, PLAYLISTS_JSON_ENCRYPTED)
        }
    }

    private fun clearPlaylistValidators(prefs: MutablePreferences) {
        prefs.remove(PLAYLIST_ETAG)
        prefs.remove(PLAYLIST_LAST_MODIFIED)
    }

    suspend fun savePlaylistValidators(etag: String?, lastModified: String?) {
        context.dataStore.edit { prefs ->
            if (etag != null) prefs[PLAYLIST_ETAG] = etag else prefs.remove(PLAYLIST_ETAG)
            if (lastModified != null) prefs[PLAYLIST_LAST_MODIFIED] = lastModified
            else prefs.remove(PLAYLIST_LAST_MODIFIED)
        }
    }

    companion object {
        const val MAX_PLAYLISTS = 8

        private val TYPE = stringPreferencesKey("source_type")
        private val M3U_URL = stringPreferencesKey("m3u_url")
        private val M3U_URL_ENCRYPTED = stringPreferencesKey("m3u_url_encrypted_v1")
        private val XT_HOST = stringPreferencesKey("xt_host")
        private val XT_HOST_ENCRYPTED = stringPreferencesKey("xt_host_encrypted_v1")
        private val XT_USER = stringPreferencesKey("xt_user")
        private val XT_USER_ENCRYPTED = stringPreferencesKey("xt_user_encrypted_v1")
        private val XT_PASS = stringPreferencesKey("xt_pass")
        private val XT_PASS_ENCRYPTED = stringPreferencesKey("xt_pass_encrypted_v1")
        private val PLAYLIST_ETAG = stringPreferencesKey("playlist_etag")
        private val PLAYLIST_LAST_MODIFIED = stringPreferencesKey("playlist_last_modified")
        private val PLAYLIST_EXPIRES_AT = longPreferencesKey("playlist_expires_at")
        private val PLAYLISTS_JSON = stringPreferencesKey("saved_playlists_v1")
        private val PLAYLISTS_JSON_ENCRYPTED = stringPreferencesKey("saved_playlists_encrypted_v1")
        private val ACTIVE_PLAYLIST_ID = stringPreferencesKey("active_playlist_id_v1")
        private val LAST_REFRESH_AT = longPreferencesKey("last_refresh_at")
        private val LAST_EPG_REFRESH_AT = longPreferencesKey("last_epg_refresh_at")
        private val CATALOGUE_VERSION = androidx.datastore.preferences.core.intPreferencesKey("catalogue_version")
        private val LAST_PROFILE_SESSION_AT = longPreferencesKey("last_profile_session_at")
        private val ACTIVE_PROFILE_ID = stringPreferencesKey("active_profile_id")
        private val AUTO_REFRESH_ENABLED = booleanPreferencesKey("auto_refresh_enabled")
        private val TRAILERS_AUTOPLAY = booleanPreferencesKey("trailers_autoplay")
        private val HARDWARE_AV_SYNC = booleanPreferencesKey("hardware_av_sync")
        private val PARENTAL_PIN = stringPreferencesKey("parental_pin")
        private val PARENTAL_PIN_ENCRYPTED = stringPreferencesKey("parental_pin_encrypted_v1")
        private val PARENTAL_PIN_HASH = stringPreferencesKey("parental_pin_hash_v1")
        private val FRAME_RATE_MATCHING = booleanPreferencesKey("frame_rate_matching")
        private val PLAYER_ASPECT = stringPreferencesKey("player_aspect")
        private val AUDIO_LANGUAGE = stringPreferencesKey("audio_language")
        private val SUBTITLE_LANGUAGE = stringPreferencesKey("subtitle_language")
        private val UI_LANGUAGE = stringPreferencesKey("ui_language")
        private val AUTO_REFRESH_HOUR = intPreferencesKey("auto_refresh_hour")
        private val CATEGORY_FILTER = stringPreferencesKey("category_filter")
        private const val TYPE_M3U = "m3u"
        private const val TYPE_XTREAM = "xtream"
        private const val TYPE_M3U_FILE = "m3u_file"
        private const val RECENT_SEARCHES_MAX = 6
        private const val DEFAULT_PROFILE_ID = "default"
        private const val DEFAULT_AUTO_REFRESH_HOUR = 3
        private const val DEFAULT_CATEGORY_FILTER = "NL, UK, US, USA, EN"
    }
}
