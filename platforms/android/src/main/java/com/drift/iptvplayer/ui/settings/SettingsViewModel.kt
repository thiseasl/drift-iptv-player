package com.drift.iptvplayer.ui.settings

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.launchIn
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.flow.filterNotNull
import com.drift.iptvplayer.data.settings.SourceTester
import com.drift.iptvplayer.data.settings.SourceTestResult
import com.drift.iptvplayer.data.settings.PhoneSetupServer
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.R
import com.drift.iptvplayer.data.settings.SourceConfig
import com.drift.iptvplayer.data.settings.SavedPlaylist
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

enum class SourceType { M3u, Xtream }

data class SettingsUiState(
    val type: SourceType = SourceType.M3u,
    val m3uUrl: String = "",
    val host: String = "",
    val username: String = "",
    val password: String = "",
    val playlistExpirationDate: String = "",
    val playlistName: String = "",
    val savedPlaylists: List<SavedPlaylist> = emptyList(),
    val activePlaylistId: String? = null,
    val categoryFilter: String = "",
    val saving: Boolean = false,
    val savedOnce: Boolean = false,
    val validationError: String? = null,
    val refreshing: Boolean = false,
    val refreshError: String? = null,
    val autoRefreshEnabled: Boolean = false,
    val autoRefreshHour: Int = 3,
    val trailersAutoplay: Boolean = true,
    val hardwareAvSync: Boolean = true,
    val frameRateMatching: Boolean = true,
    val parentalPinSet: Boolean = false,
    val playerAspect: String = "FIT",
    val audioLanguage: String = "",
    val subtitleLanguage: String = "",
    val uiLanguage: String = "en",
    val backupMessage: String? = null,
    val testing: Boolean = false,
    val testResult: SourceTestResult? = null,
    /** Set when a phone just sent the form, so the screen can say so. */
    val filledFromPhone: Boolean = false,
)

/** All language identifiers available from Android's locale database ("" means no preference). */
val LanguageChoices: List<String> = (
    java.util.Locale.getISOLanguages().asSequence() +
        java.util.Locale.getAvailableLocales().asSequence().map { it.language }
    )
    .filter { it.isNotBlank() && it != "und" && it != "zxx" }
    .distinct()
    .sortedBy { java.util.Locale.forLanguageTag(it).getDisplayLanguage(java.util.Locale.ENGLISH) }
    .toList()

/** Aspect-ratio choices, matching the player's AspectMode names. */
val AspectChoices: List<String> = listOf("FIT", "FILL", "ZOOM")

class SettingsViewModel : ViewModel() {

    private val app = IptvApp.get()
    private val _state = MutableStateFlow(SettingsUiState())
    val state: StateFlow<SettingsUiState> = _state.asStateFlow()

    private var initialSource: SourceConfig? = null
    private var initialCategoryFilter: String = ""

    init {
        viewModelScope.launch {
            val current = app.settings.sourceConfig.first()
            initialSource = current
            when (current) {
                is SourceConfig.M3u -> _state.update { it.copy(type = SourceType.M3u, m3uUrl = current.url) }
                is SourceConfig.M3uFile -> _state.update {
                    it.copy(type = SourceType.M3u, m3uUrl = "", validationError = "This playlist was imported from a local file. Manage it in the mobile app.")
                }
                is SourceConfig.Xtream -> _state.update {
                    it.copy(
                        type = SourceType.Xtream,
                        host = current.host,
                        username = current.username,
                        password = current.password,
                    )
                }
                null -> Unit
            }
            initialCategoryFilter = app.settings.categoryFilter.first()
            _state.update {
                it.copy(
                    playlistExpirationDate = app.settings.manualPlaylistExpiresAt.first()
                        ?.let { expiry -> Instant.ofEpochMilli(expiry).atZone(ZoneId.systemDefault()).toLocalDate().toString() }
                        .orEmpty(),
                    categoryFilter = initialCategoryFilter,
                    autoRefreshEnabled = app.settings.autoRefreshEnabled.first(),
                    autoRefreshHour = app.settings.autoRefreshHour.first(),
                    trailersAutoplay = app.settings.trailersAutoplay.first(),
                    hardwareAvSync = app.settings.hardwareAvSync.first(),
                    frameRateMatching = app.settings.frameRateMatching.first(),
                    parentalPinSet = app.settings.parentalPinSet.first(),
                    playerAspect = app.settings.playerAspect.first(),
                    audioLanguage = app.settings.preferredAudioLanguage.first(),
                    subtitleLanguage = app.settings.preferredSubtitleLanguage.first(),
                    uiLanguage = app.settings.uiLanguage.first(),
                )
            }
            app.settings.savedPlaylists.combine(app.settings.activePlaylistId) { playlists, activeId ->
                playlists to (activeId ?: playlists.firstOrNull()?.id)
            }.onEach { (playlists, activeId) ->
                _state.update { it.copy(savedPlaylists = playlists, activePlaylistId = activeId) }
            }.launchIn(viewModelScope)
            // Only after the stored values are in: a phone submission must win over them.
            PhoneSetupServer.submission
                .filterNotNull()
                .onEach { applyPhoneSubmission(it) }
                .launchIn(viewModelScope)
        }
        app.refreshUseCase.refreshing
            .onEach { r -> _state.update { it.copy(refreshing = r) } }
            .launchIn(viewModelScope)
        app.refreshUseCase.lastError
            .onEach { e -> _state.update { it.copy(refreshError = e) } }
            .launchIn(viewModelScope)
    }

    private fun applyPhoneSubmission(sub: PhoneSetupServer.Submission) {
        PhoneSetupServer.consume()
        _state.update {
            if (sub.type.equals("m3u", ignoreCase = true)) {
                it.copy(type = SourceType.M3u, m3uUrl = sub.m3uUrl, playlistExpirationDate = sub.expirationDate.orEmpty(), testResult = null, validationError = null, filledFromPhone = true)
            } else {
                it.copy(
                    type = SourceType.Xtream,
                    host = sub.host,
                    username = sub.username,
                    password = sub.password,
                    playlistExpirationDate = sub.expirationDate.orEmpty(),
                    testResult = null,
                    validationError = null,
                    filledFromPhone = true,
                )
            }
        }
    }

    fun setType(type: SourceType) { _state.update { it.copy(type = type, validationError = null, testResult = null) } }
    fun setM3uUrl(v: String) { _state.update { it.copy(m3uUrl = v, validationError = null) } }
    fun setHost(v: String) { _state.update { it.copy(host = v, validationError = null) } }
    fun setUsername(v: String) { _state.update { it.copy(username = v, validationError = null) } }
    fun setPassword(v: String) { _state.update { it.copy(password = v, validationError = null) } }
    fun setPlaylistExpirationDate(v: String) { _state.update { it.copy(playlistExpirationDate = v.trim(), validationError = null) } }
    fun setPlaylistName(v: String) { _state.update { it.copy(playlistName = v, validationError = null) } }
    fun setCategoryFilter(v: String) { _state.update { it.copy(categoryFilter = v) } }

    /** Validated source from the form fields, or null after setting a validation error. */
    private fun buildSource(): SourceConfig? {
        val s = _state.value
        return when (s.type) {
            SourceType.M3u -> {
                val url = normaliseUrl(s.m3uUrl) ?: run { fail(R.string.settings_invalid_m3u); return null }
                SourceConfig.M3u(url)
            }
            SourceType.Xtream -> {
                val host = normaliseUrl(s.host) ?: run { fail(R.string.settings_invalid_host); return null }
                if (s.username.isBlank()) { fail(R.string.settings_invalid_user); return null }
                SourceConfig.Xtream(host.trimEnd('/'), s.username.trim(), s.password)
            }
        }
    }

    fun testConnection() {
        if (_state.value.testing) return
        val source = buildSource() ?: return
        _state.update { it.copy(testing = true, testResult = null, validationError = null) }
        viewModelScope.launch {
            val result = SourceTester.test(source)
            _state.update { it.copy(testing = false, testResult = result) }
        }
    }

    fun setTrailersAutoplay(enabled: Boolean) {
        _state.update { it.copy(trailersAutoplay = enabled) }
        viewModelScope.launch { app.settings.setTrailersAutoplay(enabled) }
    }

    fun setParentalPin(pin: String) {
        _state.update { it.copy(parentalPinSet = pin.isNotEmpty()) }
        viewModelScope.launch { app.settings.setParentalPin(pin) }
    }

    fun setFrameRateMatching(enabled: Boolean) {
        _state.update { it.copy(frameRateMatching = enabled) }
        viewModelScope.launch { app.settings.setFrameRateMatching(enabled) }
    }

    fun setHardwareAvSync(enabled: Boolean) {
        _state.update { it.copy(hardwareAvSync = enabled) }
        viewModelScope.launch { app.settings.setHardwareAvSync(enabled) }
    }

    fun cycleAspect() {
        val next = AspectChoices[(AspectChoices.indexOf(_state.value.playerAspect) + 1).mod(AspectChoices.size)]
        _state.update { it.copy(playerAspect = next) }
        viewModelScope.launch { app.settings.setPlayerAspect(next) }
    }

    fun cycleAudioLanguage() {
        val options = listOf("") + LanguageChoices
        val next = options[(options.indexOf(_state.value.audioLanguage) + 1).mod(options.size)]
        _state.update { it.copy(audioLanguage = next) }
        viewModelScope.launch { app.settings.setPreferredAudioLanguage(next) }
    }

    fun setAudioLanguage(code: String) {
        _state.update { it.copy(audioLanguage = code) }
        viewModelScope.launch { app.settings.setPreferredAudioLanguage(code) }
    }

    /** Cycles no preference → off → each language. */
    fun cycleSubtitleLanguage() {
        val options = listOf("", "off") + LanguageChoices
        val next = options[(options.indexOf(_state.value.subtitleLanguage) + 1).mod(options.size)]
        _state.update { it.copy(subtitleLanguage = next) }
        viewModelScope.launch { app.settings.setPreferredSubtitleLanguage(next) }
    }

    fun setSubtitleLanguage(code: String) {
        _state.update { it.copy(subtitleLanguage = code) }
        viewModelScope.launch { app.settings.setPreferredSubtitleLanguage(code) }
    }

    fun setUiLanguage(code: String) {
        _state.update { it.copy(uiLanguage = code) }
        viewModelScope.launch { app.settings.setUiLanguage(code) }
    }

    fun exportSources(): String = com.drift.iptvplayer.data.settings.SourceBackup.serialize(_state.value.savedPlaylists)

    fun importSources(raw: String) {
        val imported = com.drift.iptvplayer.data.settings.SourceBackup.parse(raw)
        if (imported.isEmpty()) {
            _state.update { it.copy(backupMessage = "This file is not a valid DRIFT source backup.") }
            return
        }
        viewModelScope.launch {
            imported.forEach { record ->
                if (app.settings.savedPlaylists.first().size >= com.drift.iptvplayer.data.settings.SettingsStore.MAX_PLAYLISTS) return@forEach
                when (record.type) {
                    "m3u" -> app.settings.addPlaylist(record.name, SourceConfig.M3u(record.playlistUrl.orEmpty()))
                    "xtream" -> _state.update {
                        it.copy(backupMessage = "Imported ${record.name}. Enter the Xtream password, then save.")
                    }
                }
            }
            _state.update { it.copy(backupMessage = "Imported source backup. Enter Xtream passwords before connecting.") }
        }
    }

    fun save(onDone: () -> Unit) {
        val s = _state.value
        val newSource: SourceConfig = buildSource() ?: return
        viewModelScope.launch {
            _state.update { it.copy(saving = true, validationError = null) }
            when (newSource) {
                is SourceConfig.M3u -> app.settings.saveM3u(newSource.url, parseExpirationDate(s.playlistExpirationDate))
                is SourceConfig.Xtream ->
                    app.settings.saveXtream(newSource.host, newSource.username, newSource.password, parseExpirationDate(s.playlistExpirationDate))
                is SourceConfig.M3uFile -> Unit
            }
            val filterChanged = s.categoryFilter.trim() != initialCategoryFilter.trim()
            if (filterChanged) app.settings.setCategoryFilter(s.categoryFilter)
            // A new source (or filter) makes the cached catalogue wrong; refresh right away
            // instead of waiting for the 6h staleness check on the home screen.
            if (newSource != initialSource || filterChanged) {
                initialSource = newSource
                initialCategoryFilter = s.categoryFilter.trim()
                app.appScope.launch { app.refreshUseCase() }
            }
            _state.update { it.copy(saving = false, savedOnce = true) }
            onDone()
        }
    }

    fun addPlaylist() {
        val s = _state.value
        if (s.savedPlaylists.size >= 8) {
            _state.update { it.copy(validationError = app.getString(R.string.settings_playlist_limit)) }
            return
        }
        if (s.playlistName.isBlank()) {
            _state.update { it.copy(validationError = app.getString(R.string.settings_playlist_name_required)) }
            return
        }
        val newSource = buildSource() ?: return
        viewModelScope.launch {
            _state.update { it.copy(saving = true, validationError = null) }
            runCatching {
                app.settings.addPlaylist(s.playlistName, newSource, parseExpirationDate(s.playlistExpirationDate))
            }.onSuccess {
                initialSource = newSource
                _state.update { it.copy(saving = false, savedOnce = true, playlistName = "") }
                app.appScope.launch { app.refreshUseCase() }
            }.onFailure {
                _state.update { it.copy(saving = false, validationError = app.getString(R.string.settings_playlist_add_failed)) }
            }
        }
    }

    fun selectPlaylist(playlist: SavedPlaylist) {
        viewModelScope.launch {
            if (!app.settings.selectPlaylist(playlist.id)) return@launch
            val previous = initialSource
            initialSource = playlist.config
            applyPlaylistToForm(playlist)
            if (previous != playlist.config) app.appScope.launch { app.refreshUseCase() }
        }
    }

    fun deletePlaylist(playlist: SavedPlaylist) {
        viewModelScope.launch {
            val wasActive = _state.value.activePlaylistId == playlist.id
            if (!app.settings.deletePlaylist(playlist.id) || !wasActive) return@launch
            val active = app.settings.savedPlaylists.first().firstOrNull { it.id != playlist.id } ?: return@launch
            initialSource = active.config
            applyPlaylistToForm(active)
            app.appScope.launch { app.refreshUseCase() }
        }
    }

    private fun applyPlaylistToForm(playlist: SavedPlaylist) {
        val expiration = playlist.expiresAtMs?.let { expiry ->
            Instant.ofEpochMilli(expiry).atZone(ZoneId.systemDefault()).toLocalDate().toString()
        }.orEmpty()
        _state.update {
            when (val source = playlist.config) {
                is SourceConfig.M3u -> it.copy(
                    type = SourceType.M3u,
                    m3uUrl = source.url,
                    host = "",
                    username = "",
                    password = "",
                    playlistExpirationDate = expiration,
                    testResult = null,
                    validationError = null,
                )
                is SourceConfig.M3uFile -> it.copy(
                    type = SourceType.M3u,
                    m3uUrl = "",
                    host = "",
                    username = "",
                    password = "",
                    playlistExpirationDate = expiration,
                    testResult = null,
                    validationError = "This playlist was imported from a local file. Manage it in the mobile app.",
                )
                is SourceConfig.Xtream -> it.copy(
                    type = SourceType.Xtream,
                    m3uUrl = "",
                    host = source.host,
                    username = source.username,
                    password = source.password,
                    playlistExpirationDate = expiration,
                    testResult = null,
                    validationError = null,
                )
            }
        }
    }

    private fun fail(messageRes: Int) {
        _state.update { it.copy(validationError = app.getString(messageRes)) }
    }

    fun setAutoRefreshEnabled(enabled: Boolean) {
        _state.update { it.copy(autoRefreshEnabled = enabled) }
        viewModelScope.launch { app.settings.setAutoRefreshEnabled(enabled) }
    }

    /** Cycles 0..23 for both buttons so remote-only users can reach any hour in ≤12 presses. */
    fun bumpAutoRefreshHour(delta: Int) {
        val next = ((_state.value.autoRefreshHour + delta) % 24 + 24) % 24
        _state.update { it.copy(autoRefreshHour = next) }
        viewModelScope.launch { app.settings.setAutoRefreshHour(next) }
    }

    fun refreshNow() {
        if (_state.value.refreshing) return
        app.appScope.launch { app.refreshUseCase() }
    }

    private companion object {
        fun parseExpirationDate(value: String): Long? = runCatching {
            LocalDate.parse(value.trim())
                .atStartOfDay(ZoneId.systemDefault())
                .toInstant()
                .toEpochMilli()
        }.getOrNull()

        /** Adds `http://` when the scheme is missing; null when the result isn't a valid URL. */
        fun normaliseUrl(raw: String): String? {
            val trimmed = raw.trim()
            if (trimmed.isEmpty()) return null
            val withScheme = if (trimmed.contains("://")) trimmed else "http://$trimmed"
            return withScheme.takeIf { it.toHttpUrlOrNull() != null }
        }
    }
}
