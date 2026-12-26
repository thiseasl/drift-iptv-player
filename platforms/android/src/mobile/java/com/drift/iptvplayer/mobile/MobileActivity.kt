package com.drift.iptvplayer.mobile

import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Card
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.viewinterop.AndroidView
import androidx.media3.common.MediaItem
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.PlayerView
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.ContentScale
import coil.compose.AsyncImage
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import com.drift.iptvplayer.ui.settings.DriftPremiumSection
import androidx.lifecycle.viewmodel.compose.viewModel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import kotlinx.coroutines.launch
import java.io.File
import java.util.UUID
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.R
import com.drift.iptvplayer.data.ContentType
import com.drift.iptvplayer.data.m3u.M3uParser
import com.drift.iptvplayer.data.AdultContent
import com.drift.iptvplayer.data.db.ChannelEntity
import com.drift.iptvplayer.data.db.ProgrammeEntity
import com.drift.iptvplayer.data.db.toDomain
import com.drift.iptvplayer.data.settings.SourceConfig
import com.drift.iptvplayer.data.settings.MobileSourceValidator
import com.drift.iptvplayer.data.settings.SourceBackup
import com.drift.iptvplayer.data.settings.SourceTester
import com.drift.iptvplayer.data.settings.SourceTestResult
import com.drift.iptvplayer.player.PlayerActivity
import com.drift.iptvplayer.ui.seriesdetail.Episode
import com.drift.iptvplayer.ui.seriesdetail.SeriesDetailState
import com.drift.iptvplayer.ui.seriesdetail.SeriesDetailViewModel
import com.drift.iptvplayer.ui.seriesdetail.SeriesRef
import com.drift.iptvplayer.ui.seriesdetail.SeriesSeason
import com.drift.iptvplayer.ui.theme.IptvPalette
import com.drift.iptvplayer.ui.theme.IptvTheme
import com.drift.iptvplayer.ui.profiles.ProfilesViewModel
import com.drift.iptvplayer.ui.mobile.MobileCatalogueFilter

class MobileActivity : ComponentActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            IptvTheme {
                MobileHome(
                    onPlay = { channel, resumeMs ->
                        startActivity(
                            Intent(this, PlayerActivity::class.java).apply {
                                putExtra(PlayerActivity.EXTRA_CHANNEL_ID, channel.id)
                                putExtra(PlayerActivity.EXTRA_SCOPE_TYPE, channel.type)
                                putExtra(PlayerActivity.EXTRA_MOBILE_MODE, true)
                                putExtra(PlayerActivity.EXTRA_RESUME_POSITION_MS, resumeMs)
                            },
                        )
                    },
                    onPlayEpisode = { episode, season, series, resumeMs ->
                        val episodes = season.episodes
                        startActivity(
                            Intent(this, PlayerActivity::class.java).apply {
                                putExtra(PlayerActivity.EXTRA_CHANNEL_ID, episode.id)
                                putExtra(PlayerActivity.EXTRA_MOBILE_MODE, true)
                                putExtra(PlayerActivity.EXTRA_RESUME_POSITION_MS, resumeMs)
                                putExtra(PlayerActivity.EXTRA_ADHOC_IDS, episodes.map { it.id }.toTypedArray())
                                putExtra(PlayerActivity.EXTRA_ADHOC_URLS, episodes.map { it.streamUrl }.toTypedArray())
                                putExtra(PlayerActivity.EXTRA_ADHOC_NAMES, episodes.map { it.title }.toTypedArray())
                                putExtra(PlayerActivity.EXTRA_ADHOC_TYPE, ContentType.SERIES.name)
                                putExtra(PlayerActivity.EXTRA_SERIES_CHANNEL_ID, series.channelId)
                                putExtra(PlayerActivity.EXTRA_SERIES_NAME, series.name)
                                putExtra(PlayerActivity.EXTRA_SERIES_COVER, series.cover)
                                putExtra(PlayerActivity.EXTRA_SERIES_SEASON, season.number)
                                putExtra(PlayerActivity.EXTRA_SERIES_EPISODE_NUMBERS, episodes.map { it.episodeNumber }.toIntArray())
                                putExtra(PlayerActivity.EXTRA_SERIES_EPISODE_COVERS, episodes.map { it.coverUrl.orEmpty() }.toTypedArray())
                                putExtra(PlayerActivity.EXTRA_SERIES_EPISODE_DURATIONS, episodes.map { it.durationSecs }.toLongArray())
                            },
                        )
                    },
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun MobileHome(
    onPlay: (ChannelEntity, Long) -> Unit,
    onPlayEpisode: (Episode, SeriesSeason, SeriesRef, Long) -> Unit,
) {
    val app = IptvApp.get()
    val context = LocalContext.current
    val source by app.settings.sourceConfig.collectAsState(initial = null)
    val uiLanguage by app.settings.uiLanguage.collectAsState(initial = "en")
    val savedPlaylists by app.settings.savedPlaylists.collectAsState(initial = emptyList())
    val activePlaylistId by app.settings.activePlaylistId.collectAsState(initial = null)
    val channels by app.database.channelDao().observeChannels().collectAsState(initial = emptyList())
    val profileId by app.activeProfileId.collectAsState()
    val profiles by remember { app.database.profileDao().observeProfiles() }
        .collectAsState(initial = emptyList())
    val profilesViewModel: ProfilesViewModel = viewModel()
    val profilesUi by profilesViewModel.state.collectAsState()
    val activeProfileName = profiles.firstOrNull { it.id == profileId }?.name ?: stringResource(R.string.mobile_default_profile)
    val kidsMode by app.kidsMode.collectAsState()
    val pinSet by app.settings.parentalPinSet.collectAsState(initial = false)
    var pinPrompt by remember { mutableStateOf<MobilePinPrompt?>(null) }
    var pinSetupFollowUp by remember { mutableStateOf<MobilePinPrompt?>(null) }
    var pendingProfileId by remember { mutableStateOf<String?>(null) }
    var pinError by remember { mutableStateOf<String?>(null) }
    val favoriteIds by remember(profileId) {
        app.database.channelDao().observeFavoriteIds(profileId)
    }.collectAsState(initial = emptyList())
    val recentSearches by remember(profileId) {
        app.settings.recentSearches(profileId)
    }.collectAsState(initial = emptyList())
    val continueWatchingMovies by remember(profileId) {
        app.database.channelDao().observeContinueWatching(
            profileId = profileId,
            type = ContentType.MOVIE.name,
            finishThresholdMs = 60_000L,
            limit = 10,
        )
    }.collectAsState(initial = emptyList())

    val recentlyWatchedMovies by remember(profileId) {
        app.database.channelDao().observeRecentlyWatchedChannels(
            profileId = profileId,
            type = ContentType.MOVIE.name,
            limit = 10,
        )
    }.collectAsState(initial = emptyList())
    val recentlyWatchedTv by remember(profileId) {
        app.database.channelDao().observeRecentlyWatchedChannels(
            profileId = profileId,
            type = ContentType.TV.name,
            limit = 10,
        )
    }.collectAsState(initial = emptyList())
    val recentlyWatchedEpisodes by remember(profileId) {
        app.database.channelDao().observeRecentlyWatchedEpisodes(profileId, limit = 10)
    }.collectAsState(initial = emptyList())

    // Series episodes live outside the channels table, so use their dedicated progress projection.
    val continueWatchingEpisodes by remember(profileId) {
        app.database.channelDao().observeContinueWatchingEpisodes(
            profileId = profileId,
            finishThresholdMs = 60_000L,
            limit = 10,
        )
    }.collectAsState(initial = emptyList())
    val visibleContinueWatchingMovies = if (kidsMode) {
        continueWatchingMovies.filterNot { AdultContent.isAdultContent(it.channel.name, it.channel.groupTitle) }
    } else continueWatchingMovies
    val visibleContinueWatchingEpisodes = if (kidsMode) {
        continueWatchingEpisodes.filterNot {
            AdultContent.isAdultContent(it.episode.seriesName, it.seriesGroupTitle) ||
                AdultContent.isAdultContent(it.episode.episodeTitle, it.seriesGroupTitle)
        }
    } else continueWatchingEpisodes

    val visibleRecentlyWatchedMovies = if (kidsMode) {
        recentlyWatchedMovies.filterNot { AdultContent.isAdultContent(it.channel.name, it.channel.groupTitle) }
    } else recentlyWatchedMovies
    val visibleRecentlyWatchedTv = if (kidsMode) {
        recentlyWatchedTv.filterNot { AdultContent.isAdultContent(it.channel.name, it.channel.groupTitle) }
    } else recentlyWatchedTv
    val visibleRecentlyWatchedEpisodes = if (kidsMode) {
        recentlyWatchedEpisodes.filterNot {
            AdultContent.isAdultContent(it.episode.seriesName, it.seriesGroupTitle) ||
                AdultContent.isAdultContent(it.episode.episodeTitle, it.seriesGroupTitle)
        }
    } else recentlyWatchedEpisodes

    val refreshing by app.refreshUseCase.refreshing.collectAsState()
    val refreshError by app.refreshUseCase.lastError.collectAsState()
    val refreshProgress by app.refreshUseCase.progress.collectAsState()
    val scope = rememberCoroutineScope()

    val seriesViewModel: SeriesDetailViewModel = viewModel()
    val seriesState by seriesViewModel.state.collectAsState()
    var selectedSeries by remember { mutableStateOf<ChannelEntity?>(null) }
    var programmesByEpgKey by remember { mutableStateOf<Map<String, List<ProgrammeEntity>>>(emptyMap()) }
    var epgNow by remember { mutableLongStateOf(System.currentTimeMillis()) }

    // The EPG refresh worker owns feed downloads and persistence. The mobile catalogue
    // reads the local programme cache and refreshes the schedule once a minute.
    LaunchedEffect(channels) {
        val epgKeys = channels.mapNotNull { it.epgChannelId?.takeIf(String::isNotBlank) }.distinct()
        if (epgKeys.isEmpty()) {
            programmesByEpgKey = emptyMap()
            return@LaunchedEffect
        }
        while (true) {
            val now = System.currentTimeMillis()
            val programmes = app.database.channelDao().programmesForKeys(
                keys = epgKeys,
                from = now - 6L * 60 * 60 * 1000,
                to = now + 24L * 60 * 60 * 1000,
            )
            programmesByEpgKey = programmes.groupBy { it.channelKey }
            epgNow = now
            kotlinx.coroutines.delay(60_000L)
        }
    }

    LaunchedEffect(selectedSeries?.id) {
        selectedSeries?.let { series ->
            seriesViewModel.load(
                seriesId = series.id.removePrefix("xt-series:"),
                preview = series.toDomain(),
            )
        }
    }

    var showEmptySetup by rememberSaveable(source) { mutableStateOf(source == null) }
    var showLanguageDialog by remember { mutableStateOf(false) }
    var showExitConfirm by remember { mutableStateOf(false) }
    var editing by rememberSaveable(source) { mutableStateOf(false) }
    var useXtream by rememberSaveable(source) { mutableStateOf(source is SourceConfig.Xtream) }
    var useFile by rememberSaveable(source) { mutableStateOf(source is SourceConfig.M3uFile) }
    // Source URLs and provider credentials may contain secrets; never put them in
    // Android's saved-instance-state Bundle. Restore only the selected source mode.
    var playlistUrl by remember(source) {
        mutableStateOf((source as? SourceConfig.M3u)?.url.orEmpty())
    }
    var server by remember(source) {
        mutableStateOf((source as? SourceConfig.Xtream)?.host.orEmpty())
    }
    var username by remember(source) {
        mutableStateOf((source as? SourceConfig.Xtream)?.username.orEmpty())
    }
    var password by remember(source) {
        mutableStateOf((source as? SourceConfig.Xtream)?.password.orEmpty())
    }
    var selectedType by rememberSaveable { mutableStateOf(ContentType.TV.name) }
    var showHome by rememberSaveable { mutableStateOf(true) }
    var miniChannel by remember { mutableStateOf<ChannelEntity?>(null) }
    var radiosOnly by rememberSaveable { mutableStateOf(false) }
    var showProfileMenu by remember { mutableStateOf(false) }
    var showProfileEditor by remember { mutableStateOf(false) }
    var showDeleteProfileConfirmation by remember { mutableStateOf(false) }
    var favoritesOnly by rememberSaveable { mutableStateOf(false) }
    var selectedGroup by rememberSaveable { mutableStateOf("All") }
    var groupSearch by rememberSaveable { mutableStateOf("") }
    var showCategoryPicker by remember { mutableStateOf(false) }
    var search by rememberSaveable { mutableStateOf("") }
    var formError by remember { mutableStateOf<String?>(null) }
    var playlistName by remember { mutableStateOf("") }
    var showPlaylistMenu by remember { mutableStateOf(false) }
    var showDeletePlaylistConfirmation by remember { mutableStateOf(false) }
    var showRenamePlaylistDialog by remember { mutableStateOf(false) }
    var showPremiumDialog by remember { mutableStateOf(false) }
    var showHelpDialog by remember { mutableStateOf(false) }
    var connectionStatus by remember { mutableStateOf<String?>(null) }
    var backupMessage by remember { mutableStateOf<String?>(null) }
    val backupImportLauncher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val raw = withContext(Dispatchers.IO) {
                context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
            }.orEmpty()
            val imported = SourceBackup.parse(raw)
            if (imported.isEmpty()) {
                backupMessage = context.getString(R.string.mobile_backup_invalid)
                return@launch
            }
            var added = 0
            imported.forEach { record ->
                if (savedPlaylists.size + added >= 8) return@forEach
                runCatching {
                    when (record.type) {
                        "m3u" -> app.settings.addPlaylist(record.name, SourceConfig.M3u(record.playlistUrl.orEmpty()))
                        "xtream" -> backupMessage = context.getString(R.string.mobile_backup_xtream, record.name)
                    }
                    if (record.type == "m3u") added += 1
                }
            }
            backupMessage = context.getString(R.string.mobile_backup_imported, added)
        }
    }
    var renamePlaylistName by remember { mutableStateOf("") }
    var importedFileName by remember(source) { mutableStateOf((source as? SourceConfig.M3uFile)?.fileName) }
    var importedFileLabel by remember(source) { mutableStateOf((source as? SourceConfig.M3uFile)?.displayName) }
    val m3uFilePicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
        if (uri != null) {
            scope.launch {
                formError = null
                try {
                    val imported = withContext(Dispatchers.IO) {
                        val displayName = context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                            ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
                            ?.takeIf { it.isNotBlank() } ?: uri.lastPathSegment?.substringAfterLast('/') ?: "playlist.m3u8"
                        val safeName = UUID.randomUUID().toString() + ".m3u8"
                        val directory = File(context.filesDir, "playlist-imports").apply { mkdirs() }
                        val target = File(directory, safeName)
                        try {
                            context.contentResolver.openInputStream(uri)?.use { input ->
                                target.outputStream().buffered().use { output ->
                                    val buffer = ByteArray(16 * 1024)
                                    var total = 0L
                                    while (true) {
                                        val read = input.read(buffer)
                                        if (read < 0) break
                                        total += read
                                        require(total <= 50L * 1024L * 1024L) { context.getString(R.string.mobile_file_too_large) }
                                        output.write(buffer, 0, read)
                                    }
                                }
                            } ?: error(context.getString(R.string.mobile_file_open_failed))
                            val header = target.bufferedReader(Charsets.UTF_8).use { it.readLine().orEmpty().trimStart('\uFEFF') }
                            require(header.startsWith("#EXTM3U")) { context.getString(R.string.mobile_file_invalid) }
                            val entries = target.bufferedReader(Charsets.UTF_8).useLines { M3uParser.parse(it) }
                            require(entries.isNotEmpty()) { context.getString(R.string.mobile_file_empty) }
                            safeName to displayName
                        } catch (error: Throwable) {
                            target.delete()
                            throw error
                        }
                    }
                    importedFileName = imported.first
                    importedFileLabel = imported.second
                    useXtream = false
                    useFile = true
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (error: Throwable) {
                    formError = error.message?.take(240) ?: context.getString(R.string.mobile_import_failed)
                }
            }
        }
    }

    // Keep Android system Back inside the mobile navigation hierarchy instead of
    // unexpectedly closing the app from source settings or a series detail page.
    BackHandler(enabled = miniChannel != null || selectedSeries != null || (editing && source != null) || (!showHome && !editing && channels.isNotEmpty())) {
        when {
            miniChannel != null -> miniChannel = null
            selectedSeries != null -> selectedSeries = null
            editing && source != null -> {
                editing = false
                formError = null
            }
            !showHome -> showHome = true
        }
    }

    val availableGroups by remember(channels, selectedType, kidsMode, radiosOnly) {
        derivedStateOf {
            channels.asSequence()
                .filter { it.type == selectedType }
                .filter { !kidsMode || !AdultContent.isAdultContent(it.name, it.groupTitle) }
                .filter {
                    if (!radiosOnly) true
                    else {
                        val haystack = "${it.name} ${it.groupTitle.orEmpty()}".lowercase()
                        haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")
                    }
                }
                .mapNotNull { it.groupTitle?.trim()?.takeIf { group -> group.isNotEmpty() } }
                .distinct()
                .sortedBy { it.lowercase() }
                .toList()
        }
    }

    val visibleGroups by remember(availableGroups, groupSearch) {
        derivedStateOf {
            if (groupSearch.isBlank()) availableGroups
            else availableGroups.filter { it.contains(groupSearch, ignoreCase = true) }
        }
    }

    // If Kids Mode or a content-type change hides the selected category,
    // fall back to All rather than leaving the catalogue on an empty filter.
    LaunchedEffect(availableGroups, selectedGroup) {
        if (selectedGroup != "All" && selectedGroup !in availableGroups) {
            selectedGroup = "All"
        }
    }

    // Persist a profile-scoped search only after the user pauses typing.
    LaunchedEffect(search, profileId) {
        val query = search.trim()
        if (query.length >= 2) {
            delay(700)
            app.settings.pushRecentSearch(profileId, query)
        }
    }
    val visibleChannels by remember(channels, selectedType, selectedGroup, search, favoriteIds, favoritesOnly, kidsMode, radiosOnly) {
        derivedStateOf {
            MobileCatalogueFilter.filter(
                items = channels,
                selectedType = selectedType,
                selectedGroup = selectedGroup,
                search = search,
                favoriteIds = favoriteIds.toSet(),
                favoritesOnly = favoritesOnly,
                kidsMode = kidsMode,
                id = ChannelEntity::id,
                type = ChannelEntity::type,
                name = ChannelEntity::name,
                group = ChannelEntity::groupTitle,
                radiosOnly = radiosOnly,
            )
        }
    }

    Surface(
        modifier = Modifier
            .fillMaxSize()
            .background(IptvPalette.BackgroundDeep),
        color = IptvPalette.BackgroundDeep,
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .then(if (editing) Modifier.verticalScroll(rememberScrollState()) else Modifier)
                .padding(horizontal = 20.dp, vertical = 24.dp)
                .imePadding(),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column {
                    Text(
                        text = "DRIFT",
                        color = Color.White,
                        fontSize = 30.sp,
                        fontWeight = FontWeight.Bold,
                    )
                    Text(
                        text = stringResource(R.string.mobile_tagline),
                        color = IptvPalette.TextSecondary,
                        style = MaterialTheme.typography.bodyMedium,
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(onClick = { showPremiumDialog = true }) {
                        Text(stringResource(R.string.mobile_premium))
                    }
                    Button(onClick = { showHelpDialog = true }) {
                        Text(stringResource(R.string.settings_help_title))
                    }
                    Box {
                        Button(onClick = { showPlaylistMenu = true }) {
                            Text(savedPlaylists.firstOrNull { it.id == activePlaylistId }?.name?.take(14) ?: stringResource(R.string.mobile_playlists))
                        }
                        DropdownMenu(
                            expanded = showPlaylistMenu,
                            onDismissRequest = { showPlaylistMenu = false },
                        ) {
                            savedPlaylists.forEach { playlist ->
                                DropdownMenuItem(
                                    text = { Text(if (playlist.id == activePlaylistId) "✓ " + playlist.name else playlist.name) },
                                    onClick = {
                                        showPlaylistMenu = false
                                        scope.launch {
                                            if (app.settings.selectPlaylist(playlist.id)) {
                                                editing = false
                                                formError = null
                                                val refreshed = app.refreshUseCase(force = true)
                                                refreshed.exceptionOrNull()?.let { formError = it.message ?: context.getString(R.string.mobile_load_failed) }
                                            }
                                        }
                                    },
                                )
                            }
                            if (savedPlaylists.isNotEmpty()) {
                                DropdownMenuItem(
                                    text = { Text(stringResource(R.string.mobile_rename_playlist)) },
                                    onClick = {
                                        showPlaylistMenu = false
                                        renamePlaylistName = savedPlaylists.firstOrNull { it.id == activePlaylistId }?.name.orEmpty()
                                        showRenamePlaylistDialog = true
                                    },
                                )
                            }
                            if (savedPlaylists.size > 1) {
                                DropdownMenuItem(
                                    text = { Text(stringResource(R.string.mobile_delete_playlist), color = MaterialTheme.colorScheme.error) },
                                    onClick = {
                                        showPlaylistMenu = false
                                        showDeletePlaylistConfirmation = true
                                    },
                                )
                            }
                            DropdownMenuItem(
                                text = { Text(stringResource(R.string.mobile_add_playlist)) },
                                enabled = savedPlaylists.size < 8,
                                onClick = {
                                    showPlaylistMenu = false
                                    playlistName = ""
                                    editing = true
                                },
                            )
                        }
                    }
                    Box {
                    Button(onClick = { showProfileMenu = true }, modifier = Modifier.testTag("mobile.profile.menu")) {
                        Text(activeProfileName.take(18))
                    }
                    DropdownMenu(
                        expanded = showProfileMenu,
                        onDismissRequest = { showProfileMenu = false },
                    ) {
                        profiles.forEach { profile ->
                            DropdownMenuItem(
                                text = { Text(if (profile.id == profileId) "✓ ${profile.name}" else profile.name) },
                                onClick = {
                                    showProfileMenu = false
                                    if (kidsMode && profile.id != profileId) {
                                        pendingProfileId = profile.id
                                        pinError = null
                                        pinSetupFollowUp = if (pinSet) null else MobilePinPrompt.LeaveProfile
                                        pinPrompt = if (pinSet) MobilePinPrompt.LeaveProfile else MobilePinPrompt.Setup
                                    } else {
                                        scope.launch { app.settings.setActiveProfile(profile.id) }
                                    }
                                },
                            )
                        }
                        DropdownMenuItem(
                            text = { Text(stringResource(R.string.mobile_add_profile)) },
                            modifier = Modifier.testTag("mobile.profile.add"),
                            onClick = {
                                showProfileMenu = false
                                profilesViewModel.startCreating(context.getString(R.string.profiles_default_new_name))
                                showProfileEditor = true
                            },
                        )
                        DropdownMenuItem(
                            text = { Text(stringResource(if (pinSet) R.string.mobile_change_kids_pin else R.string.mobile_set_kids_pin)) },
                            onClick = {
                                showProfileMenu = false
                                pinError = null
                                pinSetupFollowUp = null
                                pinPrompt = if (pinSet) MobilePinPrompt.ConfirmCurrentThenSetup else MobilePinPrompt.Setup
                            },
                        )
                        if (pinSet) {
                            DropdownMenuItem(
                                text = { Text(stringResource(R.string.mobile_remove_kids_pin)) },
                                onClick = {
                                    showProfileMenu = false
                                    pinError = null
                                    pinPrompt = MobilePinPrompt.RemovePin
                                },
                            )
                        }
                        DropdownMenuItem(
                            text = { Text(stringResource(R.string.mobile_rename_profile)) },
                            modifier = Modifier.testTag("mobile.profile.rename"),
                            onClick = {
                                showProfileMenu = false
                                profilesViewModel.startEditing(profileId)
                                showProfileEditor = true
                            },
                        )
                        if (profileId != com.drift.iptvplayer.data.db.IptvDatabase.DEFAULT_PROFILE_ID) {
                            DropdownMenuItem(
                                text = { Text(stringResource(R.string.mobile_delete_profile), color = MaterialTheme.colorScheme.error) },
                                onClick = {
                                    showProfileMenu = false
                                    if (kidsMode) {
                                        pinError = null
                                        pinSetupFollowUp = if (pinSet) null else MobilePinPrompt.DeleteProfile
                                        pinPrompt = if (pinSet) MobilePinPrompt.DeleteProfile else MobilePinPrompt.Setup
                                    } else {
                                        showDeleteProfileConfirmation = true
                                    }
                                },
                            )
                        }
                    }
                    }
                }
            }
            if (showProfileEditor && profilesUi.editing != null) {
                val draft = profilesUi.editing!!
                AlertDialog(
                    onDismissRequest = {
                        profilesViewModel.cancelEditing()
                        showProfileEditor = false
                    },
                    title = { Text(stringResource(if (draft.isNew) R.string.mobile_create_profile else R.string.mobile_rename_profile_title), modifier = Modifier.testTag("mobile.profile.dialog.title")) },
                    text = {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            OutlinedTextField(
                                value = draft.name,
                                onValueChange = profilesViewModel::updateDraftName,
                                label = { Text(stringResource(R.string.mobile_profile_name)) },
                                singleLine = true,
                                modifier = Modifier.testTag("mobile.profile.name"),
                            )
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween,
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(stringResource(R.string.mobile_kids_profile), modifier = Modifier.testTag("mobile.profile.kids"))
                                    Text(stringResource(R.string.mobile_kids_profile_body), modifier = Modifier.testTag("mobile.profile.kids.description"), color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
                                }
                                Switch(
                                    checked = draft.isKids,
                                    onCheckedChange = { enabled ->
                                        if (!enabled && draft.isKids) {
                                            pinError = null
                                            pinSetupFollowUp = if (pinSet) null else MobilePinPrompt.DisableKids
                                            pinPrompt = if (pinSet) MobilePinPrompt.DisableKids else MobilePinPrompt.Setup
                                        } else {
                                            profilesViewModel.updateDraftKids(enabled)
                                        }
                                    },
                                )
                            }
                        }
                    },
                    confirmButton = {
                        Button(
                            onClick = {
                                profilesViewModel.saveEditing()
                                showProfileEditor = false
                            },
                            enabled = draft.name.isNotBlank(),
                            modifier = Modifier.testTag("mobile.profile.save"),
                        ) { Text(stringResource(R.string.mobile_save)) }
                    },
                    dismissButton = {
                        Button(onClick = {
                            profilesViewModel.cancelEditing()
                            showProfileEditor = false
                        }) { Text(stringResource(R.string.mobile_cancel)) }
                    },
                )
            }
            pinPrompt?.let { prompt ->
                MobilePinDialog(
                    title = when (prompt) {
                        MobilePinPrompt.Setup -> stringResource(R.string.mobile_pin_setup)
                        MobilePinPrompt.ConfirmCurrentThenSetup -> stringResource(R.string.mobile_pin_confirm_current)
                        MobilePinPrompt.RemovePin -> stringResource(R.string.mobile_pin_remove)
                        else -> stringResource(R.string.mobile_pin_enter)
                    },
                    confirmLabel = stringResource(if (prompt == MobilePinPrompt.Setup) R.string.mobile_save_pin else R.string.mobile_continue),
                    requireConfirmation = prompt == MobilePinPrompt.Setup,
                    error = pinError ?: if (prompt == MobilePinPrompt.Setup && pinSetupFollowUp != null) {
                        stringResource(R.string.mobile_pin_required)
                    } else {
                        null
                    },
                    onSubmit = { entered ->
                        scope.launch {
                            when (prompt) {
                                MobilePinPrompt.Setup -> {
                                    app.settings.setParentalPin(entered)
                                    pinError = null
                                    pinPrompt = pinSetupFollowUp
                                    pinSetupFollowUp = null
                                }
                                MobilePinPrompt.ConfirmCurrentThenSetup -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        pinPrompt = MobilePinPrompt.Setup
                                        pinError = null
                                    } else {
                                        pinError = context.getString(R.string.mobile_pin_incorrect)
                                    }
                                }
                                MobilePinPrompt.RemovePin -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        app.settings.setParentalPin("")
                                        pinPrompt = null
                                        pinError = null
                                    } else {
                                        pinError = context.getString(R.string.mobile_pin_incorrect)
                                    }
                                }
                                MobilePinPrompt.LeaveProfile -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        pendingProfileId?.let { app.settings.setActiveProfile(it) }
                                        pendingProfileId = null
                                        pinPrompt = null
                                        pinError = null
                                    } else {
                                        pinError = context.getString(R.string.mobile_pin_incorrect)
                                    }
                                }
                                MobilePinPrompt.DisableKids -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        profilesViewModel.updateDraftKids(false)
                                        pinPrompt = null
                                        pinError = null
                                    } else {
                                        pinError = context.getString(R.string.mobile_pin_incorrect)
                                    }
                                }
                                MobilePinPrompt.DeleteProfile -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        pinPrompt = null
                                        pinError = null
                                        showDeleteProfileConfirmation = true
                                    } else {
                                        pinError = context.getString(R.string.mobile_pin_incorrect)
                                    }
                                }
                            }
                        }
                    },
                    onCancel = {
                        pinPrompt = null
                        pinSetupFollowUp = null
                        pendingProfileId = null
                        pinError = null
                    },
                )
            }
            if (showHelpDialog) {
                AlertDialog(
                    onDismissRequest = { showHelpDialog = false },
                    title = { Text(stringResource(R.string.mobile_help_title)) },
                    text = { Text(stringResource(R.string.settings_help_body)) },
                    confirmButton = { Button(onClick = { showHelpDialog = false }) { Text(stringResource(R.string.mobile_close)) } },
                )
            }
            if (showLanguageDialog) {
                AlertDialog(
                    onDismissRequest = { showLanguageDialog = false },
                    title = { Text("Change the language") },
                    text = {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            listOf("en" to "English", "el" to "Ελληνικά", "es" to "Español", "fr" to "Français", "de" to "Deutsch").forEach { (code, label) ->
                                Button(
                                    onClick = {
                                        scope.launch {
                                            app.settings.setUiLanguage(code)
                                            (context as? android.app.Activity)?.recreate()
                                        }
                                    },
                                    modifier = Modifier.fillMaxWidth(),
                                ) { Text(label) }
                            }
                        }
                    },
                    confirmButton = { Button(onClick = { showLanguageDialog = false }) { Text(stringResource(R.string.mobile_close)) } },
                )
            }
            if (showExitConfirm) {
                AlertDialog(
                    onDismissRequest = { showExitConfirm = false },
                    title = { Text("Exit the application") },
                    text = { Text("Are you sure you want to close this application?") },
                    confirmButton = {
                        Button(onClick = { (context as? android.app.Activity)?.finish() }) { Text("Exit") }
                    },
                    dismissButton = { Button(onClick = { showExitConfirm = false }) { Text("Stay in the App") } },
                )
            }
            if (showPremiumDialog) {
                Dialog(onDismissRequest = { showPremiumDialog = false }) {
                    Surface(
                        modifier = Modifier.fillMaxWidth().padding(16.dp),
                        shape = MaterialTheme.shapes.large,
                    ) {
                        Column(
                            modifier = Modifier.padding(20.dp).verticalScroll(rememberScrollState()),
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            Text("DRIFT " + stringResource(R.string.mobile_premium), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                            DriftPremiumSection()
                            Button(onClick = { showPremiumDialog = false }) { Text(stringResource(R.string.mobile_close)) }
                        }
                    }
                }
            }
            if (showDeleteProfileConfirmation) {
                AlertDialog(
                    onDismissRequest = { showDeleteProfileConfirmation = false },
                    title = { Text(stringResource(R.string.mobile_delete_profile_title)) },
                    text = { Text(stringResource(R.string.mobile_delete_profile_body)) },
                    confirmButton = {
                        Button(onClick = {
                            profilesViewModel.delete(profileId)
                            showDeleteProfileConfirmation = false
                        }) { Text(stringResource(R.string.mobile_delete)) }
                    },
                    dismissButton = {
                        Button(onClick = { showDeleteProfileConfirmation = false }) { Text(stringResource(R.string.mobile_cancel)) }
                    },
                )
            }
            if (showRenamePlaylistDialog) {
                AlertDialog(
                    onDismissRequest = { showRenamePlaylistDialog = false },
                    title = { Text(stringResource(R.string.mobile_rename_playlist_title)) },
                    text = {
                        OutlinedTextField(
                            value = renamePlaylistName,
                            onValueChange = { renamePlaylistName = it.take(80) },
                            label = { Text(stringResource(R.string.mobile_playlist_name)) },
                            singleLine = true,
                        )
                    },
                    confirmButton = {
                        Button(onClick = {
                            scope.launch {
                                val active = savedPlaylists.firstOrNull { it.id == activePlaylistId }
                                if (active == null) {
                                    formError = context.getString(R.string.mobile_no_active_playlist)
                                    return@launch
                                }
                                runCatching {
                                    app.settings.renamePlaylist(active.id, renamePlaylistName)
                                }.onSuccess {
                                    showRenamePlaylistDialog = false
                                    formError = null
                                }.onFailure { error ->
                                    formError = error.message ?: context.getString(R.string.mobile_rename_failed)
                                }
                            }
                        }, enabled = renamePlaylistName.isNotBlank()) { Text(stringResource(R.string.mobile_save)) }
                    },
                    dismissButton = {
                        Button(onClick = { showRenamePlaylistDialog = false }) { Text(stringResource(R.string.mobile_cancel)) }
                    },
                )
            }
            if (showDeletePlaylistConfirmation) {
                AlertDialog(
                    onDismissRequest = { showDeletePlaylistConfirmation = false },
                    title = { Text(stringResource(R.string.mobile_delete_playlist_title)) },
                    text = { Text(stringResource(R.string.mobile_delete_playlist_body)) },
                    confirmButton = {
                        Button(onClick = {
                            showDeletePlaylistConfirmation = false
                            scope.launch {
                                val active = savedPlaylists.firstOrNull { it.id == activePlaylistId }
                                if (active != null && app.settings.deletePlaylist(active.id)) {
                                    (active.config as? SourceConfig.M3uFile)?.let { local ->
                                        val stillReferenced = savedPlaylists.any { playlist ->
                                            playlist.id != active.id &&
                                                (playlist.config as? SourceConfig.M3uFile)?.fileName == local.fileName
                                        }
                                        if (!stillReferenced) {
                                            File(context.filesDir, "playlist-imports/${local.fileName}").delete()
                                        }
                                    }
                                    val refreshed = app.refreshUseCase(force = true)
                                    refreshed.exceptionOrNull()?.let { formError = it.message ?: context.getString(R.string.mobile_remaining_load_failed) }
                                }
                            }
                        }) { Text(stringResource(R.string.mobile_delete)) }
                    },
                    dismissButton = {
                        Button(onClick = { showDeletePlaylistConfirmation = false }) { Text(stringResource(R.string.mobile_cancel)) }
                    },
                )
            }
            Spacer(Modifier.height(24.dp))

            if (selectedSeries != null) {
                SeriesDetailMobile(
                    modifier = Modifier.weight(1f),
                    state = seriesState,
                    onBack = { selectedSeries = null },
                    onSelectSeason = seriesViewModel::selectSeason,
                    onToggleFavorite = seriesViewModel::toggleFavorite,
                    onPlayEpisode = { episode, season, resumeMs ->
                        val series = seriesState.seriesChannelId?.let { id ->
                            SeriesRef(id, seriesState.title, seriesState.cover)
                        } ?: return@SeriesDetailMobile
                        onPlayEpisode(episode, season, series, resumeMs)
                    },
                )
            } else if (showEmptySetup && source == null) {
                MobileEmptySetup(
                    language = uiLanguage,
                    onUpload = { showEmptySetup = false; editing = true },
                    onRefresh = { scope.launch { app.refreshUseCase(force = true) } },
                    onLanguage = { showLanguageDialog = true },
                    onExit = { showExitConfirm = true },
                )
            } else if (editing) {
                SourceSetup(
                    useXtream = useXtream,
                    useFile = useFile,
                    onTypeChanged = { useXtream = it; useFile = false; formError = null },
                    onFileTypeChanged = { useFile = it; useXtream = false; formError = null },
                    selectedFileLabel = importedFileLabel,
                    playlistName = playlistName,
                    onPlaylistNameChanged = { playlistName = it },
                    savedPlaylistCount = savedPlaylists.size,
                    onPickFile = { m3uFilePicker.launch(arrayOf("application/x-mpegURL", "audio/x-mpegurl", "application/vnd.apple.mpegurl", "text/plain", "application/octet-stream", "*/*")) },
                    playlistUrl = playlistUrl,
                    onPlaylistUrlChanged = { playlistUrl = it },
                    server = server,
                    onServerChanged = { server = it },
                    username = username,
                    onUsernameChanged = { username = it },
                    password = password,
                    onPasswordChanged = { password = it },
                    error = formError,
                    saving = refreshing,
                    onSave = {
                        formError = null
                        scope.launch {
                            try {
                                val newSource: SourceConfig = if (useFile) {
                                    val fileName = importedFileName ?: throw IllegalArgumentException(context.getString(R.string.mobile_choose_file_first))
                                    SourceConfig.M3uFile(fileName, importedFileLabel ?: context.getString(R.string.mobile_imported_playlist))
                                } else if (useXtream) {
                                    MobileSourceValidator.validateXtream(server, username, password)?.let {
                                        throw IllegalArgumentException(localizeMobileSourceError(context, it))
                                    }
                                    SourceConfig.Xtream(server.trim().trimEnd('/'), username.trim(), password)
                                } else {
                                    MobileSourceValidator.validateM3uUrl(playlistUrl)?.let {
                                        throw IllegalArgumentException(localizeMobileSourceError(context, it))
                                    }
                                    SourceConfig.M3u(playlistUrl.trim())
                                }
                                if (playlistName.isNotBlank()) {
                                    require(savedPlaylists.size < 8) { context.getString(R.string.mobile_playlist_limit_error) }
                                    app.settings.addPlaylist(playlistName.trim(), newSource)
                                    playlistName = ""
                                } else {
                                    when (newSource) {
                                        is SourceConfig.M3u -> app.settings.saveM3u(newSource.url)
                                        is SourceConfig.M3uFile -> app.settings.saveM3uFile(newSource.fileName, newSource.displayName)
                                        is SourceConfig.Xtream -> app.settings.saveXtream(newSource.host, newSource.username, newSource.password)
                                    }
                                }
                                val result = app.refreshUseCase(force = true)
                                result.exceptionOrNull()?.let { throw it }
                                editing = false
                                showHome = true
                            } catch (cancelled: CancellationException) {
                                throw cancelled
                            } catch (error: Throwable) {
                                formError = error.message?.take(240) ?: context.getString(R.string.mobile_source_load_failed)
                            }
                        }
                    },
                    onCancel = {
                        editing = false
                        formError = null
                        if (source == null) showEmptySetup = true
                    },
                )
            } else if (showHome && channels.isNotEmpty()) {
                MobilePlayerHome(
                    playlistName = savedPlaylists.firstOrNull { it.id == activePlaylistId }?.name ?: "DRIFT",
                    hasLive = channels.any { it.type == ContentType.TV.name },
                    hasMovies = channels.any { it.type == ContentType.MOVIE.name },
                    hasSeries = channels.any { it.type == ContentType.SERIES.name },
                    onLive = { selectedType = ContentType.TV.name; radiosOnly = false; selectedGroup = "All"; showHome = false },
                    onMovies = { selectedType = ContentType.MOVIE.name; radiosOnly = false; selectedGroup = "All"; showHome = false },
                    onSeries = { selectedType = ContentType.SERIES.name; radiosOnly = false; selectedGroup = "All"; showHome = false },
                    onRadios = { selectedType = ContentType.TV.name; radiosOnly = true; selectedGroup = "All"; showHome = false },
                    onRefresh = { scope.launch { app.refreshUseCase(force = true) } },
                    onChangePlaylist = { editing = true },
                    onSettings = { showPremiumDialog = true },
                    onHelp = { showHelpDialog = true },
                )
            } else {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Button(
                        onClick = {
                            scope.launch { app.refreshUseCase(force = true) }
                        },
                        enabled = !refreshing,
                        modifier = Modifier.weight(1f),
                    ) {
                        Text(stringResource(if (refreshing) R.string.mobile_refreshing else R.string.mobile_refresh_catalogue))
                    }
                    Button(onClick = { editing = true }) {
                        Text(stringResource(R.string.mobile_source_settings))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    Button(onClick = {
                        scope.launch {
                            val next = when (uiLanguage) {
                                "en" -> "el"
                                "el" -> "es"
                                "es" -> "fr"
                                "fr" -> "de"
                                else -> "en"
                            }
                            app.settings.setUiLanguage(next)
                            (context as? android.app.Activity)?.recreate()
                        }
                    }) { Text(stringResource(R.string.mobile_language_value, uiLanguage)) }
                    Button(onClick = {
                        scope.launch {
                            val current = source ?: return@launch
                            connectionStatus = when (val result = SourceTester.test(current)) {
                                is SourceTestResult.Ok -> context.getString(R.string.mobile_test_ok, result.live.toString(), result.movies.toString(), result.series.toString())
                                is SourceTestResult.Failed -> result.detail ?: result.reason.name
                            }
                        }
                    }) { Text(stringResource(R.string.settings_test)) }
                    Button(onClick = {
                        val backup = SourceBackup.serialize(savedPlaylists)
                        context.startActivity(
                            Intent(Intent.ACTION_SEND).apply {
                                type = "application/json"
                                putExtra(Intent.EXTRA_TEXT, backup)
                            },
                        )
                    }) { Text(stringResource(R.string.settings_export_sources)) }
                    Button(onClick = { backupImportLauncher.launch(arrayOf("application/json", "text/plain")) }) {
                        Text(stringResource(R.string.settings_import_sources))
                    }
                }
                connectionStatus?.let { Text(it, color = IptvPalette.TextSecondary) }
                backupMessage?.let { Text(it, color = IptvPalette.TextSecondary) }

                if (refreshing) {
                    val stageLabel = when (refreshProgress?.stage) {
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Downloading -> stringResource(R.string.mobile_downloading)
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Live -> stringResource(R.string.mobile_loading_live)
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Movies -> stringResource(R.string.mobile_loading_movies)
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Series -> stringResource(R.string.mobile_loading_series)
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Saving -> stringResource(R.string.mobile_saving_catalogue)
                        null -> stringResource(R.string.mobile_preparing_catalogue)
                    }
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(top = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text(stageLabel, color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
                            refreshProgress?.takeIf { it.count > 0 }?.let {
                                Text("${it.count} items", color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
                            }
                        }
                        LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                    }
                }
                refreshError?.let {
                    Text(it, color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(top = 8.dp))
                }
                Spacer(Modifier.height(20.dp))
                val recentChannelRows = when (selectedType) {
                    ContentType.TV.name -> visibleRecentlyWatchedTv
                    ContentType.MOVIE.name -> visibleRecentlyWatchedMovies
                    else -> emptyList()
                }
                if (recentChannelRows.isNotEmpty()) {
                    Text(
                        stringResource(R.string.mobile_recently_watched),
                        color = IptvPalette.TextSecondary,
                        style = MaterialTheme.typography.labelLarge,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.height(8.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        recentChannelRows.forEach { recent ->
                            Card(modifier = Modifier.width(240.dp)) {
                                Column(
                                    modifier = Modifier.padding(14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    Text(recent.channel.name, fontWeight = FontWeight.SemiBold, maxLines = 2)
                                    Text(
                                        recent.channel.groupTitle ?: stringResource(R.string.mobile_uncategorised),
                                        color = IptvPalette.TextSecondary,
                                        style = MaterialTheme.typography.bodySmall,
                                    )
                                    Button(onClick = { onPlay(recent.channel, 0L) }) {
                                        Text(stringResource(if (selectedType == ContentType.TV.name) R.string.mobile_tune_in else R.string.mobile_watch_again))
                                    }
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }
                if (selectedType == ContentType.SERIES.name && visibleRecentlyWatchedEpisodes.isNotEmpty()) {
                    Text(
                        stringResource(R.string.mobile_recently_watched),
                        color = IptvPalette.TextSecondary,
                        style = MaterialTheme.typography.labelLarge,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.height(8.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        visibleRecentlyWatchedEpisodes.forEach { recent ->
                            val stored = recent.episode
                            Card(modifier = Modifier.width(280.dp)) {
                                Column(
                                    modifier = Modifier.padding(14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    Text(stored.seriesName, fontWeight = FontWeight.SemiBold, maxLines = 2)
                                    Text(
                                        "S${stored.seasonNumber} · E${stored.episodeNumber} — ${stored.episodeTitle}",
                                        color = IptvPalette.TextSecondary,
                                        style = MaterialTheme.typography.bodySmall,
                                        maxLines = 2,
                                    )
                                    Button(onClick = {
                                        scope.launch {
                                            app.database.channelDao()
                                                .getChannelById(stored.seriesChannelId)
                                                ?.let { selectedSeries = it }
                                        }
                                    }) {
                                        Text(stringResource(R.string.mobile_open_series))
                                    }
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }

                if (selectedType == ContentType.MOVIE.name && visibleContinueWatchingMovies.isNotEmpty()) {
                    Text(
                        stringResource(R.string.mobile_continue_watching),
                        color = IptvPalette.TextSecondary,
                        style = MaterialTheme.typography.labelLarge,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.height(8.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        visibleContinueWatchingMovies.forEach { progress ->
                            val fraction = if (progress.durationMs > 0L) {
                                (progress.positionMs.toFloat() / progress.durationMs).coerceIn(0f, 1f)
                            } else 0f
                            Card(modifier = Modifier.width(280.dp)) {
                                Column(
                                    modifier = Modifier.padding(14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    Text(progress.channel.name, fontWeight = FontWeight.SemiBold, maxLines = 2)
                                    Text(
                                        "${(fraction * 100).toInt()}% watched",
                                        color = IptvPalette.TextSecondary,
                                        style = MaterialTheme.typography.bodySmall,
                                    )
                                    Button(onClick = {
                                        onPlay(progress.channel, progress.positionMs)
                                    }) {
                                        Text(stringResource(R.string.mobile_continue))
                                    }
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }
                if (selectedType == ContentType.SERIES.name && visibleContinueWatchingEpisodes.isNotEmpty()) {
                    Text(
                        stringResource(R.string.mobile_continue_watching),
                        color = IptvPalette.TextSecondary,
                        style = MaterialTheme.typography.labelLarge,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.height(8.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        visibleContinueWatchingEpisodes.forEach { progress ->
                            val fraction = if (progress.durationMs > 0L) {
                                (progress.positionMs.toFloat() / progress.durationMs).coerceIn(0f, 1f)
                            } else 0f
                            Card(modifier = Modifier.width(280.dp)) {
                                Column(
                                    modifier = Modifier.padding(14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    Text(progress.episode.seriesName, fontWeight = FontWeight.SemiBold, maxLines = 2)
                                    Text(
                                        "S" + progress.episode.seasonNumber + " · E" + progress.episode.episodeNumber + " — " + progress.episode.episodeTitle,
                                        color = IptvPalette.TextSecondary,
                                        style = MaterialTheme.typography.bodySmall,
                                        maxLines = 2,
                                    )
                                    Text(
                                        (fraction * 100).toInt().toString() + "% watched",
                                        color = IptvPalette.TextSecondary,
                                        style = MaterialTheme.typography.bodySmall,
                                    )
                                    Button(onClick = {
                                        scope.launch {
                                            app.database.channelDao()
                                                .getChannelById(progress.episode.seriesChannelId)
                                                ?.let { selectedSeries = it }
                                        }
                                    }) {
                                        Text(stringResource(R.string.mobile_continue_series))
                                    }
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ContentType.entries.forEach { type ->
                        FilterChip(
                            selected = selectedType == type.name,
                            onClick = { selectedType = type.name; selectedGroup = "All" },
                            label = { Text(type.name) },
                        )
                    }
                    FilterChip(
                        selected = favoritesOnly,
                        onClick = { favoritesOnly = !favoritesOnly },
                        label = { Text(stringResource(R.string.mobile_favourites)) },
                    )
                }
                Spacer(Modifier.height(12.dp))
                if (availableGroups.isNotEmpty()) {
                    Button(
                        onClick = { groupSearch = ""; showCategoryPicker = true },
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(if (selectedGroup == "All") stringResource(R.string.mobile_choose_category_count, availableGroups.size) else selectedGroup)
                    }
                    Spacer(Modifier.height(12.dp))
                }
                if (showCategoryPicker) {
                    ModalBottomSheet(onDismissRequest = { showCategoryPicker = false }) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 20.dp)
                                .padding(bottom = 24.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            Text(stringResource(R.string.mobile_choose_category), fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                            OutlinedTextField(
                                value = groupSearch,
                                onValueChange = { groupSearch = it },
                                label = { Text(stringResource(R.string.mobile_search_categories)) },
                                singleLine = true,
                                modifier = Modifier.fillMaxWidth(),
                            )
                            LazyColumn(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .heightIn(max = 480.dp),
                                verticalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                item {
                                    FilterChip(
                                        selected = selectedGroup == "All",
                                        onClick = { selectedGroup = "All"; showCategoryPicker = false },
                                        label = { Text(stringResource(R.string.mobile_all_categories)) },
                                        modifier = Modifier.fillMaxWidth(),
                                    )
                                }
                                items(visibleGroups) { group ->
                                    FilterChip(
                                        selected = selectedGroup == group,
                                        onClick = { selectedGroup = group; showCategoryPicker = false },
                                        label = { Text(group) },
                                        modifier = Modifier.fillMaxWidth(),
                                    )
                                }
                                if (visibleGroups.isEmpty()) {
                                    item { Text(stringResource(R.string.mobile_no_matching_categories), color = IptvPalette.TextSecondary) }
                                }
                            }
                        }
                    }
                }
                OutlinedTextField(
                    value = search,
                    onValueChange = { search = it },
                    label = { Text(stringResource(R.string.mobile_search_catalogue)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth().testTag("mobile.search"),
                )
                if (search.isBlank() && recentSearches.isNotEmpty()) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.search_recent), color = IptvPalette.TextSecondary, style = MaterialTheme.typography.labelMedium)
                            Spacer(Modifier.weight(1f))
                            FilterChip(
                                selected = false,
                                onClick = { scope.launch { app.settings.clearRecentSearches(profileId) } },
                                label = { Text(stringResource(R.string.mobile_clear)) },
                            )
                        }
                        Row(
                            modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            recentSearches.forEach { query ->
                                FilterChip(
                                    selected = false,
                                    onClick = { search = query },
                                    label = { Text(query) },
                                )
                            }
                        }
                    }
                }
                Spacer(Modifier.height(12.dp))
                Text(
                    text = stringResource(R.string.mobile_items_count, visibleChannels.size),
                    color = IptvPalette.TextSecondary,
                    style = MaterialTheme.typography.labelLarge,
                )
                Spacer(Modifier.height(8.dp))
                if (visibleChannels.isEmpty()) {
                    Text(
                        text = if (channels.isEmpty()) {
                            stringResource(R.string.mobile_empty_catalogue)
                        } else {
                            stringResource(R.string.mobile_no_matching_items)
                        },
                        color = IptvPalette.TextSecondary,
                        modifier = Modifier.padding(vertical = 24.dp),
                    )
                } else {
                    // Adaptive cards use one column on narrow phones and multiple columns
                    // when the available width supports them (large phones/tablets).
                    LazyVerticalGrid(
                        columns = GridCells.Adaptive(minSize = 300.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .weight(1f),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        items(visibleChannels, key = { it.id }) { channel ->
                            Card(
                                modifier = Modifier.fillMaxWidth(),
                                onClick = {
                                    when {
                                        channel.type == ContentType.SERIES.name -> selectedSeries = channel
                                        channel.streamUrl != null -> miniChannel = channel
                                    }
                                },
                            ) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                                        channel.logoUrl?.takeIf { it.isNotBlank() }?.let { logo ->
                                            AsyncImage(
                                                model = logo,
                                                contentDescription = null,
                                                contentScale = ContentScale.Fit,
                                                modifier = Modifier.width(42.dp).height(42.dp),
                                            )
                                        }
                                        Text(channel.name, fontWeight = FontWeight.SemiBold)
                                    }
                                    channel.groupTitle?.let {
                                        Text(it, color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
                                    }
                                    channel.epgChannelId?.let { epgKey ->
                                        val schedule = programmesByEpgKey[epgKey].orEmpty()
                                        val now = epgNow
                                        val current = schedule.firstOrNull { it.startMs <= now && it.stopMs > now }
                                        val next = schedule.filter { it.startMs > now }.minByOrNull { it.startMs }
                                        current?.let {
                                            Text(
                                                stringResource(R.string.mobile_now_prefix, it.title),
                                                color = IptvPalette.Accent,
                                                style = MaterialTheme.typography.bodySmall,
                                                maxLines = 1,
                                            )
                                            it.description?.takeIf { text -> text.isNotBlank() }?.let { description ->
                                                Text(
                                                    description,
                                                    color = IptvPalette.TextSecondary,
                                                    style = MaterialTheme.typography.bodySmall,
                                                    maxLines = 2,
                                                )
                                            }
                                        }
                                        next?.let {
                                            Text(
                                                stringResource(R.string.mobile_next_prefix, it.title),
                                                color = IptvPalette.TextSecondary,
                                                style = MaterialTheme.typography.bodySmall,
                                                maxLines = 1,
                                            )
                                        }
                                    }
                                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                        Button(onClick = {
                                            scope.launch {
                                                if (channel.id in favoriteIds) {
                                                    app.database.channelDao().removeFavorite(profileId, channel.id)
                                                } else {
                                                    app.database.channelDao().addFavorite(profileId, channel.id)
                                                }
                                            }
                                        }) {
                                            Text(if (channel.id in favoriteIds) "★ Saved" else "☆ Favourite")
                                        }
                                        when {
                                            channel.type == ContentType.SERIES.name -> {
                                                Button(onClick = { selectedSeries = channel }) { Text(stringResource(R.string.mobile_open)) }
                                            }
                                            channel.streamUrl != null -> {
                                                Button(onClick = { miniChannel = channel }) { Text("Mini player") }
                                                Button(onClick = { onPlay(channel, 0L) }) { Text("Enlarge") }
                                            }
                                            else -> Text(stringResource(R.string.mobile_unavailable), color = IptvPalette.TextSecondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        miniChannel?.let { channel ->
            MobileMiniPlayer(
                channel = channel,
                onEnlarge = {
                    miniChannel = null
                    onPlay(channel, 0L)
                },
                onBack = { miniChannel = null },
            )
        }
    }
}

@Composable
private fun MobileMiniPlayer(
    channel: ChannelEntity,
    onEnlarge: () -> Unit,
    onBack: () -> Unit,
) {
    val context = LocalContext.current
    val player = remember(channel.id) {
        ExoPlayer.Builder(context).build().apply {
            channel.streamUrl?.let { setMediaItem(MediaItem.fromUri(it)) }
            prepare()
            playWhenReady = true
        }
    }
    DisposableEffect(player) {
        onDispose { player.release() }
    }
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(Color(0xFF080B18))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        AndroidView(
            factory = { viewContext ->
                PlayerView(viewContext).apply {
                    this.player = player
                    useController = false
                }
            },
            modifier = Modifier.fillMaxWidth().height(180.dp),
        )
        Text(channel.name, color = Color.White, fontWeight = FontWeight.Bold)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Button(onClick = onBack) { Text("Back / Menu") }
            Button(onClick = onEnlarge) { Text("Enlarge") }
        }
    }
}

@Composable
private fun SourceSetup(
    useXtream: Boolean,
    useFile: Boolean,
    onTypeChanged: (Boolean) -> Unit,
    onFileTypeChanged: (Boolean) -> Unit,
    selectedFileLabel: String?,
    playlistName: String,
    onPlaylistNameChanged: (String) -> Unit,
    savedPlaylistCount: Int,
    onPickFile: () -> Unit,
    playlistUrl: String,
    onPlaylistUrlChanged: (String) -> Unit,
    server: String,
    onServerChanged: (String) -> Unit,
    username: String,
    onUsernameChanged: (String) -> Unit,
    password: String,
    onPasswordChanged: (String) -> Unit,
    error: String?,
    saving: Boolean,
    onSave: () -> Unit,
    onCancel: (() -> Unit)?,
) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(stringResource(R.string.mobile_connect_source), fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
        Text(
            stringResource(R.string.mobile_player_only),
            color = IptvPalette.TextSecondary,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilterChip(selected = !useXtream && !useFile, onClick = { onTypeChanged(false) }, label = { Text(stringResource(R.string.mobile_m3u_url)) })
            FilterChip(selected = useFile, onClick = { onFileTypeChanged(true) }, label = { Text(stringResource(R.string.mobile_m3u_file)) })
            FilterChip(selected = useXtream, onClick = { onTypeChanged(true) }, label = { Text(stringResource(R.string.mobile_xtream)) })
        }
        if (useFile) {
            Text(selectedFileLabel ?: stringResource(R.string.mobile_no_file), color = IptvPalette.TextSecondary)
            Button(onClick = onPickFile, modifier = Modifier.fillMaxWidth()) {
                Text(stringResource(if (selectedFileLabel == null) R.string.mobile_choose_file else R.string.mobile_choose_other_file))
            }
            Text(stringResource(R.string.mobile_file_hint), color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
        } else if (useXtream) {
            OutlinedTextField(
                value = server,
                onValueChange = onServerChanged,
                label = { Text(stringResource(R.string.mobile_server_url)) },
                singleLine = true,
                keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(keyboardType = KeyboardType.Uri),
                modifier = Modifier.fillMaxWidth(),
            )
            OutlinedTextField(username, onUsernameChanged, label = { Text(stringResource(R.string.mobile_username)) }, singleLine = true, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(
                value = password,
                onValueChange = onPasswordChanged,
                label = { Text(stringResource(R.string.mobile_password)) },
                singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                modifier = Modifier.fillMaxWidth(),
            )
        } else {
            OutlinedTextField(
                value = playlistUrl,
                onValueChange = onPlaylistUrlChanged,
                label = { Text(stringResource(R.string.mobile_playlist_url)) },
                singleLine = true,
                keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(keyboardType = KeyboardType.Uri),
                modifier = Modifier.fillMaxWidth(),
            )
        }
        OutlinedTextField(
            value = playlistName,
            onValueChange = onPlaylistNameChanged,
            label = { Text(stringResource(R.string.mobile_save_as_new)) },
            placeholder = { Text(stringResource(R.string.mobile_save_as_new_hint)) },
            singleLine = true,
            enabled = savedPlaylistCount < 8 || playlistName.isNotBlank(),
            modifier = Modifier.fillMaxWidth(),
        )
        Text(
            if (savedPlaylistCount >= 8) stringResource(R.string.mobile_playlist_limit)
            else stringResource(R.string.mobile_credentials_hint),
            color = IptvPalette.TextSecondary,
            style = MaterialTheme.typography.bodySmall,
        )
        error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Button(onClick = onSave, enabled = !saving, modifier = Modifier.weight(1f)) {
                Text(stringResource(if (saving) R.string.mobile_connecting else R.string.mobile_save_connect))
            }
            onCancel?.let { Button(onClick = it) { Text(stringResource(R.string.mobile_cancel)) } }
        }
    }
}

@Composable
private fun SeriesDetailMobile(
    modifier: Modifier = Modifier,
    state: SeriesDetailState,
    onBack: () -> Unit,
    onSelectSeason: (Int) -> Unit,
    onToggleFavorite: () -> Unit,
    onPlayEpisode: (Episode, SeriesSeason, Long) -> Unit,
) {
    val season = state.selectedSeason
    BackHandler(onBack = onBack)
    LazyColumn(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Button(onClick = onBack) { Text(stringResource(R.string.mobile_back)) }
                Button(onClick = onToggleFavorite) {
                    Text(stringResource(if (state.isFavorite) R.string.mobile_remove_list else R.string.mobile_add_list))
                }
            }
            Spacer(Modifier.height(8.dp))
            Text(state.title, fontSize = 26.sp, fontWeight = FontWeight.Bold)
            val metadata = listOfNotNull(state.releaseYear, state.genre, state.rating?.let { "★ $it" })
                .joinToString(" · ")
            if (metadata.isNotBlank()) {
                Text(metadata, color = IptvPalette.TextSecondary)
            }
            state.plot?.takeIf { it.isNotBlank() }?.let {
                Spacer(Modifier.height(8.dp))
                Text(it, color = IptvPalette.TextSecondary)
            }
            if (state.loading) {
                Spacer(Modifier.height(16.dp))
                Text(stringResource(R.string.mobile_loading_episodes), color = IptvPalette.TextSecondary)
            }
            state.error?.let {
                Spacer(Modifier.height(8.dp))
                Text(it, color = MaterialTheme.colorScheme.error)
            }
            state.nextUp?.let { next ->
                Spacer(Modifier.height(12.dp))
                Button(onClick = { onPlayEpisode(next.episode, next.season, next.resumeMs) }) {
                    Text(stringResource(if (next.isResume) R.string.mobile_continue_watching_btn else R.string.mobile_play_next))
                }
            }
        }
        if (state.seasons.isNotEmpty()) {
            item {
                Text(stringResource(R.string.mobile_seasons), color = IptvPalette.TextSecondary, style = MaterialTheme.typography.labelLarge)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    state.seasons.forEach { item ->
                        Button(onClick = { onSelectSeason(item.number) }) {
                            Text(if (item.number == state.selectedSeasonNumber) "• ${item.label}" else item.label)
                        }
                    }
                }
            }
        }
        season?.let { selected ->
            item {
                Text(
                    "${selected.episodes.size} episodes · ${state.watchedCountBySeason[selected.number] ?: 0} watched",
                    color = IptvPalette.TextSecondary,
                    style = MaterialTheme.typography.bodySmall,
                )
            }
            items(selected.episodes, key = { it.id }) { episode ->
                Card(modifier = Modifier.fillMaxWidth()) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(14.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                "E${episode.episodeNumber} · ${episode.title}",
                                fontWeight = FontWeight.SemiBold,
                            )
                            episode.airDate?.let {
                                Text(it, color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
                            }
                            episode.plot?.takeIf { it.isNotBlank() }?.let {
                                Text(
                                    it,
                                    color = IptvPalette.TextSecondary,
                                    style = MaterialTheme.typography.bodySmall,
                                    maxLines = 2,
                                )
                            }
                        }
                        Button(onClick = {
                            val resume = state.nextUp?.takeIf { it.episode.id == episode.id }?.resumeMs ?: 0L
                            onPlayEpisode(episode, selected, resume)
                        }) {
                            Text(stringResource(R.string.mobile_play))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun MobilePlayerHome(
    playlistName: String,
    hasLive: Boolean,
    hasMovies: Boolean,
    hasSeries: Boolean,
    onLive: () -> Unit,
    onMovies: () -> Unit,
    onSeries: () -> Unit,
    onRadios: () -> Unit,
    onRefresh: () -> Unit,
    onChangePlaylist: () -> Unit,
    onSettings: () -> Unit,
    onHelp: () -> Unit,
) {
    val context = LocalContext.current
    var deviceCode by remember { mutableStateOf(context.getString(R.string.premium_registering)) }
    LaunchedEffect(Unit) {
        val client = IptvApp.get().driftLicensing
        deviceCode = if (!client.isConfigured()) {
            context.getString(R.string.premium_not_configured)
        } else {
            runCatching { withContext(Dispatchers.IO) { client.registerDevice().activationCode } }
                .getOrElse { context.getString(R.string.premium_registration_unavailable) }
        }
    }
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        AsyncImage(
            model = R.drawable.drift_logo,
            contentDescription = stringResource(R.string.app_name),
            contentScale = ContentScale.Fit,
            modifier = Modifier.height(96.dp),
        )
        Spacer(Modifier.height(8.dp))
        Text("DRIFT Player", color = Color.White, fontSize = 28.sp, fontWeight = FontWeight.Bold)
        Text("YOUR PLAYLIST LINK STATUS", color = Color.White, fontWeight = FontWeight.Bold)
        Text("Current playlist: $playlistName", color = IptvPalette.TextSecondary)
        Text("Playlist saved · DRIFT Device ID activation", color = Color(0xFF59D5E6), fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(18.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
            MobileHomeTile("LIVE", hasLive, Modifier.weight(1f), onLive)
            MobileHomeTile("MOVIES", hasMovies, Modifier.weight(1f), onMovies)
            MobileHomeTile("SERIES", hasSeries, Modifier.weight(1f), onSeries)
            MobileHomeTile("RADIO", false, Modifier.weight(1f), onRadios)
        }
        Spacer(Modifier.height(16.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            Button(onClick = onRefresh, modifier = Modifier.weight(1f)) { Text("Reload / Try Again") }
            Button(onClick = onChangePlaylist, modifier = Modifier.weight(1f)) { Text(stringResource(R.string.dashboard_change_playlist)) }
        }
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            Button(onClick = onSettings, modifier = Modifier.weight(1f)) { Text("Settings") }
            Button(onClick = onHelp, modifier = Modifier.weight(1f)) { Text("Information") }
        }
        Spacer(Modifier.height(12.dp))
        Text("Local opens the list saved on this device, faster and without downloading.", color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
        Text("Device ID $deviceCode", color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
        Text("DRIFT is a media player only, and does not include any channels", color = Color(0xFF59D5E6), style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun MobileEmptySetup(
    language: String,
    onUpload: () -> Unit,
    onRefresh: () -> Unit,
    onLanguage: () -> Unit,
    onExit: () -> Unit,
) {
    Column(
        modifier = Modifier.fillMaxSize().padding(20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        AsyncImage(
            model = R.drawable.drift_logo,
            contentDescription = stringResource(R.string.app_name),
            contentScale = ContentScale.Fit,
            modifier = Modifier.height(96.dp),
        )
        Spacer(Modifier.height(8.dp))
        Text("DRIFT Player", color = Color.White, fontSize = 28.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(12.dp))
        Text("No playlist is associated with this Device ID", color = Color.White, fontWeight = FontWeight.Bold)
        Text("Add your playlist in DRIFT. Website upload does not sync into this app yet.", color = IptvPalette.TextSecondary)
        Spacer(Modifier.height(12.dp))
        val context = LocalContext.current
        var deviceCode by remember { mutableStateOf(context.getString(R.string.premium_registering)) }
        LaunchedEffect(Unit) {
            val client = IptvApp.get().driftLicensing
            deviceCode = if (!client.isConfigured()) {
                context.getString(R.string.premium_not_configured)
            } else {
                runCatching { withContext(Dispatchers.IO) { client.registerDevice().activationCode } }
                    .getOrElse { context.getString(R.string.premium_registration_unavailable) }
            }
        }
        Text("Your Device ID: $deviceCode", color = Color(0xFF59D5E6), fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(16.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            Button(onClick = onUpload, modifier = Modifier.weight(1f)) { Text("Upload your playlist") }
            Button(onClick = onRefresh, modifier = Modifier.weight(1f)) { Text(stringResource(R.string.dashboard_refresh)) }
        }
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            Button(onClick = onLanguage, modifier = Modifier.weight(1f)) { Text("Language (${language.uppercase()})") }
            Button(onClick = onExit, modifier = Modifier.weight(1f)) { Text("Power") }
        }
        Spacer(Modifier.height(16.dp))
        Text("Your Device ID: $deviceCode", color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
        Text("DRIFT is a media player only, and does not include any channels", color = Color(0xFF59D5E6), style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun MobileHomeTile(title: String, local: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        modifier = modifier.height(110.dp),
    ) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(title, fontWeight = FontWeight.Bold)
                if (local) Text("Local", style = MaterialTheme.typography.labelSmall)
            }
        }
    }
}

private fun localizeMobileSourceError(context: android.content.Context, message: String): String = when (message) {
    "Enter your M3U playlist URL." -> context.getString(R.string.mobile_enter_m3u_url)
    "Enter a valid HTTP or HTTPS playlist URL." -> context.getString(R.string.mobile_invalid_m3u_url)
    "Enter your Xtream server URL." -> context.getString(R.string.mobile_enter_xtream_url)
    "Enter a valid HTTP or HTTPS Xtream server URL." -> context.getString(R.string.mobile_invalid_xtream_url)
    "Enter the Xtream server address without embedded credentials, query parameters or fragments." ->
        context.getString(R.string.mobile_xtream_url_credentials)
    "Enter your Xtream username." -> context.getString(R.string.mobile_enter_xtream_username)
    "Enter your Xtream password." -> context.getString(R.string.mobile_enter_xtream_password)
    else -> message
}

private enum class MobilePinPrompt {
    Setup,
    ConfirmCurrentThenSetup,
    LeaveProfile,
    DisableKids,
    DeleteProfile,
    RemovePin,
}
