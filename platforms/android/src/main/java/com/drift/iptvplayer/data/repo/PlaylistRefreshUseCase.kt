package com.drift.iptvplayer.data.repo

import android.content.Context
import android.os.SystemClock
import android.util.Log
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import com.drift.iptvplayer.data.db.CategoryEntity
import com.drift.iptvplayer.data.db.ChannelDao
import com.drift.iptvplayer.data.db.toEntity
import com.drift.iptvplayer.data.remote.HttpClient
import com.drift.iptvplayer.data.settings.SettingsStore
import com.drift.iptvplayer.data.settings.SourceConfig
import com.drift.iptvplayer.data.xtream.CategoryFilter

/**
 * Single entry point for catalogue refreshes (home screen, settings, nightly worker).
 * Serialised with a mutex so two screens can't run two 2-minute bulk inserts at once;
 * [refreshing] and [lastError] are shared so every screen shows the same status.
 */
class PlaylistRefreshUseCase(
    private val context: Context,
    private val settings: SettingsStore,
    private val dao: ChannelDao,
    private val onCatalogueChanged: () -> Unit = {},
) {

    private val mutex = Mutex()
    private val epgMutex = Mutex()
    @Volatile private var activeRefreshJob: Job? = null

    fun cancelActiveRefresh() {
        activeRefreshJob?.cancel()
    }

    private val _refreshing = MutableStateFlow(false)
    /** True while the catalogue (not the EPG) is being fetched and written. */
    val refreshing: StateFlow<Boolean> = _refreshing.asStateFlow()

    private val _lastError = MutableStateFlow<String?>(null)
    val lastError: StateFlow<String?> = _lastError.asStateFlow()

    private val _progress = MutableStateFlow<ImportProgress?>(null)
    /** Stage + count of the running refresh; null when idle. */
    val progress: StateFlow<ImportProgress?> = _progress.asStateFlow()

    /**
     * @param onCatalogueReady invoked as soon as channels + categories are persisted, BEFORE
     *   the EPG write runs, so the UI can drop its spinner while the EPG persists.
     */
    suspend operator fun invoke(
        force: Boolean = false,
        onCatalogueReady: () -> Unit = {},
    ): Result<Unit> {
        if (!mutex.tryLock()) {
            // Another refresh is already running: wait for it instead of starting a second one.
            mutex.withLock { }
            onCatalogueReady()
            return _lastError.value?.let { Result.failure(IllegalStateException(it)) } ?: Result.success(Unit)
        }
        try {
            activeRefreshJob = currentCoroutineContext()[Job]
            _refreshing.value = true
            _lastError.value = null
            val result = withContext(Dispatchers.IO) {
                runCatchingCancellable {
                    refresh(force) {
                        _refreshing.value = false
                        onCatalogueReady()
                    }
                }
            }
            result.exceptionOrNull()?.let { err ->
                val safeMessage = HttpClient.safeErrorMessage(err)
                Log.w(TAG, "Refresh failed: $safeMessage")
                _lastError.value = safeMessage
                return Result.failure(IllegalStateException(safeMessage))
            }
            return result
        } finally {
            activeRefreshJob = null
            _refreshing.value = false
            _progress.value = null
            mutex.unlock()
        }
    }

    /**
     * Refreshes only the EPG (no channels, films or series). Skipped when a full refresh is
     * running, since that one writes the EPG too.
     */
    suspend fun refreshEpg(): Result<Unit> {
        if (mutex.isLocked || !epgMutex.tryLock()) return Result.success(Unit)
        return try {
            withContext(Dispatchers.IO) {
                val result = runCatchingCancellable {
                    val repo = repository() ?: return@runCatchingCancellable
                    writeEpg(repo)
                }
                result.exceptionOrNull()?.let { error ->
                    val safeMessage = HttpClient.safeErrorMessage(error)
                    Log.w(TAG, "EPG refresh failed: $safeMessage")
                    return@withContext Result.failure(IllegalStateException(safeMessage))
                }
                result
            }
        } finally {
            epgMutex.unlock()
        }
    }

    private suspend fun writeEpg(repo: PlaylistRepository) {
        val keys = dao.liveEpgKeys().toHashSet()
        if (keys.isEmpty()) return
        val programmes = repo.fetchProgrammes(keys) ?: return
        if (programmes.isEmpty()) return
        dao.replaceProgrammes(programmes)
        settings.markEpgRefresh()
        Log.i(TAG, "EPG refreshed: ${programmes.size} programmes")
    }

    private suspend fun repository(): PlaylistRepository? =
        when (val config = settings.sourceConfig.first()) {
            null -> null
            is SourceConfig.M3u -> M3uPlaylistRepository(config.url, HttpClient.iptvProvider)
            is SourceConfig.M3uFile -> {
                val safeName = config.fileName
                require(safeName.matches(Regex("[a-f0-9-]+\\.m3u8?"))) { "Invalid imported playlist reference." }
                M3uFilePlaylistRepository(context.filesDir.resolve("playlist-imports").resolve(safeName))
            }
            is SourceConfig.Xtream -> XtreamPlaylistRepository(
                config.host,
                config.username,
                config.password,
                CategoryFilter.parse(settings.categoryFilter.first()),
            )
        }

    private suspend fun refresh(force: Boolean, onCatalogueReady: () -> Unit) {
        val repo = repository() ?: error("No source configured.")

        val etag = if (force) null else settings.playlistEtag.first()
        val lastMod = if (force) null else settings.playlistLastModified.first()
        val snapshot = repo.fetch(etag, lastMod) { p -> _progress.value = p }
        if (snapshot.notModified) {
            settings.markRefreshSuccess()
            onCatalogueReady()
            epgMutex.withLock {
                runCatchingCancellable { writeEpg(repo) }
                    .onFailure {
                        Log.w(TAG, "EPG refresh failed: ${HttpClient.safeErrorMessage(it)}")
                    }
            }
            return
        }

        val t0 = SystemClock.elapsedRealtime()
        val channels = snapshot.channels.mapIndexed { i, c -> c.toEntity(i) }
        val categories = snapshot.channels
            .mapNotNull { c -> c.groupTitle?.let { it to c.type.name } }
            .distinct()
            .mapIndexed { i, (name, type) ->
                CategoryEntity(id = name, name = name, sortIndex = i, type = type)
            }
        val t1 = SystemClock.elapsedRealtime()
        Log.i(TAG, "Built ${channels.size} entities + ${categories.size} categories in ${t1 - t0}ms")

        _progress.value = ImportProgress(ImportProgress.Stage.Saving, channels.size)
        dao.replaceAll(channels, categories)
        val t2 = SystemClock.elapsedRealtime()
        Log.i(TAG, "replaceAll persisted ${channels.size} rows in ${t2 - t1}ms")

        // Commit the catalogue + validators now so a crash during the EPG write doesn't
        // force a full re-fetch on next launch.
        settings.savePlaylistValidators(snapshot.etag, snapshot.lastModified)
        settings.markRefreshSuccess()
        settings.setCatalogueVersion(CATALOGUE_VERSION)
        onCatalogueChanged()
        onCatalogueReady()

        if (snapshot.programmes.isNotEmpty()) {
            dao.replaceProgrammes(snapshot.programmes)
            settings.markEpgRefresh()
            val t3 = SystemClock.elapsedRealtime()
            Log.i(TAG, "persisted ${snapshot.programmes.size} EPG programmes in ${t3 - t2}ms")
        }
    }

    companion object {
        private const val TAG = "PlaylistRefresh"
        /** Bump when the stored catalogue gains data that only a full reload fills in. */
        const val CATALOGUE_VERSION = 15
        const val EPG_MAX_AGE_MS: Long = 6L * 3_600_000L
    }
}
