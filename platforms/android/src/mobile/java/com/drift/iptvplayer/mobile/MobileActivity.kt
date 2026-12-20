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
import androidx.compose.ui.platform.LocalContext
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
    val savedPlaylists by app.settings.savedPlaylists.collectAsState(initial = emptyList())
    val activePlaylistId by app.settings.activePlaylistId.collectAsState(initial = null)
    val channels by app.database.channelDao().observeChannels().collectAsState(initial = emptyList())
    val profileId by app.activeProfileId.collectAsState()
    val profiles by remember { app.database.profileDao().observeProfiles() }
        .collectAsState(initial = emptyList())
    val profilesViewModel: ProfilesViewModel = viewModel()
    val profilesUi by profilesViewModel.state.collectAsState()
    val activeProfileName = profiles.firstOrNull { it.id == profileId }?.name ?: "Default profile"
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

    var editing by rememberSaveable(source) { mutableStateOf(source == null) }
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
                backupMessage = "This file is not a valid DRIFT source backup."
                return@launch
            }
            var added = 0
            imported.forEach { record ->
                if (savedPlaylists.size + added >= 8) return@forEach
                runCatching {
                    when (record.type) {
                        "m3u" -> app.settings.addPlaylist(record.name, SourceConfig.M3u(record.playlistUrl.orEmpty()))
                        "xtream" -> backupMessage = "Imported ${record.name}. Enter the Xtream password, then save the playlist."
                    }
                    if (record.type == "m3u") added += 1
                }
            }
            backupMessage = "Imported $added M3U sources. Xtream backups keep host and username only; enter the password to finish."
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
                                        require(total <= 50L * 1024L * 1024L) { "Playlist files must be 50 MB or smaller." }
                                        output.write(buffer, 0, read)
                                    }
                                }
                            } ?: error("Could not open the selected file.")
                            val header = target.bufferedReader(Charsets.UTF_8).use { it.readLine().orEmpty().trimStart('\uFEFF') }
                            require(header.startsWith("#EXTM3U")) { "The selected file is not a valid M3U playlist." }
                            val entries = target.bufferedReader(Charsets.UTF_8).useLines { M3uParser.parse(it) }
                            require(entries.isNotEmpty()) { "The selected playlist contains no valid entries." }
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
                    formError = error.message?.take(240) ?: "Could not import this playlist file."
                }
            }
        }
    }

    // Keep Android system Back inside the mobile navigation hierarchy instead of
    // unexpectedly closing the app from source settings or a series detail page.
    BackHandler(enabled = selectedSeries != null || (editing && source != null)) {
        when {
            selectedSeries != null -> selectedSeries = null
            editing && source != null -> {
                editing = false
                formError = null
            }
        }
    }

    val availableGroups by remember(channels, selectedType, kidsMode) {
        derivedStateOf {
            channels.asSequence()
                .filter { it.type == selectedType }
                .filter { !kidsMode || !AdultContent.isAdultContent(it.name, it.groupTitle) }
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
    val visibleChannels by remember(channels, selectedType, selectedGroup, search, favoriteIds, favoritesOnly, kidsMode) {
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
                        text = "Your entertainment, organised.",
                        color = IptvPalette.TextSecondary,
                        style = MaterialTheme.typography.bodyMedium,
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(onClick = { showPremiumDialog = true }) {
                        Text("Premium")
                    }
                    Button(onClick = { showHelpDialog = true }) {
                        Text("Help")
                    }
                    Box {
                        Button(onClick = { showPlaylistMenu = true }) {
                            Text(savedPlaylists.firstOrNull { it.id == activePlaylistId }?.name?.take(14) ?: "Playlists")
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
                                                refreshed.exceptionOrNull()?.let { formError = it.message ?: "Could not load playlist." }
                                            }
                                        }
                                    },
                                )
                            }
                            if (savedPlaylists.isNotEmpty()) {
                                DropdownMenuItem(
                                    text = { Text("Rename active playlist") },
                                    onClick = {
                                        showPlaylistMenu = false
                                        renamePlaylistName = savedPlaylists.firstOrNull { it.id == activePlaylistId }?.name.orEmpty()
                                        showRenamePlaylistDialog = true
                                    },
                                )
                            }
                            if (savedPlaylists.size > 1) {
                                DropdownMenuItem(
                                    text = { Text("Delete active playlist", color = MaterialTheme.colorScheme.error) },
                                    onClick = {
                                        showPlaylistMenu = false
                                        showDeletePlaylistConfirmation = true
                                    },
                                )
                            }
                            DropdownMenuItem(
                                text = { Text("Add playlist") },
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
                            text = { Text("Add profile") },
                            modifier = Modifier.testTag("mobile.profile.add"),
                            onClick = {
                                showProfileMenu = false
                                profilesViewModel.startCreating("Profile %d")
                                showProfileEditor = true
                            },
                        )
                        DropdownMenuItem(
                            text = { Text(if (pinSet) "Change Kids Mode PIN" else "Set Kids Mode PIN") },
                            onClick = {
                                showProfileMenu = false
                                pinError = null
                                pinSetupFollowUp = null
                                pinPrompt = if (pinSet) MobilePinPrompt.ConfirmCurrentThenSetup else MobilePinPrompt.Setup
                            },
                        )
                        if (pinSet) {
                            DropdownMenuItem(
                                text = { Text("Remove Kids Mode PIN") },
                                onClick = {
                                    showProfileMenu = false
                                    pinError = null
                                    pinPrompt = MobilePinPrompt.RemovePin
                                },
                            )
                        }
                        DropdownMenuItem(
                            text = { Text("Rename active profile") },
                            modifier = Modifier.testTag("mobile.profile.rename"),
                            onClick = {
                                showProfileMenu = false
                                profilesViewModel.startEditing(profileId)
                                showProfileEditor = true
                            },
                        )
                        if (profileId != com.drift.iptvplayer.data.db.IptvDatabase.DEFAULT_PROFILE_ID) {
                            DropdownMenuItem(
                                text = { Text("Delete active profile", color = MaterialTheme.colorScheme.error) },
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
                    title = { Text(if (draft.isNew) "Create profile" else "Rename profile", modifier = Modifier.testTag("mobile.profile.dialog.title")) },
                    text = {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            OutlinedTextField(
                                value = draft.name,
                                onValueChange = profilesViewModel::updateDraftName,
                                label = { Text("Profile name") },
                                singleLine = true,
                                modifier = Modifier.testTag("mobile.profile.name"),
                            )
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween,
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("Kids profile", modifier = Modifier.testTag("mobile.profile.kids"))
                                    Text("Hide adult categories in this profile.", modifier = Modifier.testTag("mobile.profile.kids.description"), color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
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
                        ) { Text("Save") }
                    },
                    dismissButton = {
                        Button(onClick = {
                            profilesViewModel.cancelEditing()
                            showProfileEditor = false
                        }) { Text("Cancel") }
                    },
                )
            }
            pinPrompt?.let { prompt ->
                MobilePinDialog(
                    title = when (prompt) {
                        MobilePinPrompt.Setup -> "Set Kids Mode PIN"
                        MobilePinPrompt.ConfirmCurrentThenSetup -> "Enter current Kids Mode PIN"
                        MobilePinPrompt.RemovePin -> "Enter Kids Mode PIN to remove it"
                        else -> "Enter Kids Mode PIN"
                    },
                    confirmLabel = if (prompt == MobilePinPrompt.Setup) "Save PIN" else "Continue",
                    requireConfirmation = prompt == MobilePinPrompt.Setup,
                    error = pinError ?: if (prompt == MobilePinPrompt.Setup && pinSetupFollowUp != null) {
                        "Set a Kids Mode PIN before turning parental filtering off."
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
                                        pinError = "Incorrect Kids Mode PIN."
                                    }
                                }
                                MobilePinPrompt.RemovePin -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        app.settings.setParentalPin("")
                                        pinPrompt = null
                                        pinError = null
                                    } else {
                                        pinError = "Incorrect Kids Mode PIN."
                                    }
                                }
                                MobilePinPrompt.LeaveProfile -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        pendingProfileId?.let { app.settings.setActiveProfile(it) }
                                        pendingProfileId = null
                                        pinPrompt = null
                                        pinError = null
                                    } else {
                                        pinError = "Incorrect Kids Mode PIN."
                                    }
                                }
                                MobilePinPrompt.DisableKids -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        profilesViewModel.updateDraftKids(false)
                                        pinPrompt = null
                                        pinError = null
                                    } else {
                                        pinError = "Incorrect Kids Mode PIN."
                                    }
                                }
                                MobilePinPrompt.DeleteProfile -> {
                                    if (app.settings.verifyParentalPin(entered)) {
                                        pinPrompt = null
                                        pinError = null
                                        showDeleteProfileConfirmation = true
                                    } else {
                                        pinError = "Incorrect Kids Mode PIN."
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
                    title = { Text("DRIFT Help") },
                    text = { Text("Add an authorised M3U or Xtream source, then browse Live TV, Movies and Series. Use Search, Favourites and Continue Watching. Premium activation uses the DRIFT Device ID. DRIFT does not sell channels or playlists.") },
                    confirmButton = { Button(onClick = { showHelpDialog = false }) { Text("Close") } },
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
                            Text("DRIFT Premium", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                            DriftPremiumSection()
                            Button(onClick = { showPremiumDialog = false }) { Text("Close") }
                        }
                    }
                }
            }
            if (showDeleteProfileConfirmation) {
                AlertDialog(
                    onDismissRequest = { showDeleteProfileConfirmation = false },
                    title = { Text("Delete profile?") },
                    text = { Text("This removes the profile and its favourites and watch progress. The default profile cannot be deleted.") },
                    confirmButton = {
                        Button(onClick = {
                            profilesViewModel.delete(profileId)
                            showDeleteProfileConfirmation = false
                        }) { Text("Delete") }
                    },
                    dismissButton = {
                        Button(onClick = { showDeleteProfileConfirmation = false }) { Text("Cancel") }
                    },
                )
            }
            if (showRenamePlaylistDialog) {
                AlertDialog(
                    onDismissRequest = { showRenamePlaylistDialog = false },
                    title = { Text("Rename playlist") },
                    text = {
                        OutlinedTextField(
                            value = renamePlaylistName,
                            onValueChange = { renamePlaylistName = it.take(80) },
                            label = { Text("Playlist name") },
                            singleLine = true,
                        )
                    },
                    confirmButton = {
                        Button(onClick = {
                            scope.launch {
                                val active = savedPlaylists.firstOrNull { it.id == activePlaylistId }
                                if (active == null) {
                                    formError = "No active playlist is selected."
                                    return@launch
                                }
                                runCatching {
                                    app.settings.renamePlaylist(active.id, renamePlaylistName)
                                }.onSuccess {
                                    showRenamePlaylistDialog = false
                                    formError = null
                                }.onFailure { error ->
                                    formError = error.message ?: "Could not rename playlist."
                                }
                            }
                        }, enabled = renamePlaylistName.isNotBlank()) { Text("Save") }
                    },
                    dismissButton = {
                        Button(onClick = { showRenamePlaylistDialog = false }) { Text("Cancel") }
                    },
                )
            }
            if (showDeletePlaylistConfirmation) {
                AlertDialog(
                    onDismissRequest = { showDeletePlaylistConfirmation = false },
                    title = { Text("Delete playlist?") },
                    text = { Text("The active playlist will be removed. Another saved playlist will become active.") },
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
                                    refreshed.exceptionOrNull()?.let { formError = it.message ?: "Could not load the remaining playlist." }
                                }
                            }
                        }) { Text("Delete") }
                    },
                    dismissButton = {
                        Button(onClick = { showDeletePlaylistConfirmation = false }) { Text("Cancel") }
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
                                    val fileName = importedFileName ?: throw IllegalArgumentException("Choose an M3U playlist file first.")
                                    SourceConfig.M3uFile(fileName, importedFileLabel ?: "Imported playlist")
                                } else if (useXtream) {
                                    MobileSourceValidator.validateXtream(server, username, password)?.let {
                                        throw IllegalArgumentException(it)
                                    }
                                    SourceConfig.Xtream(server.trim().trimEnd('/'), username.trim(), password)
                                } else {
                                    MobileSourceValidator.validateM3uUrl(playlistUrl)?.let {
                                        throw IllegalArgumentException(it)
                                    }
                                    SourceConfig.M3u(playlistUrl.trim())
                                }
                                if (playlistName.isNotBlank()) {
                                    require(savedPlaylists.size < 8) { "DRIFT supports up to eight saved playlists." }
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
                            } catch (cancelled: CancellationException) {
                                throw cancelled
                            } catch (error: Throwable) {
                                formError = error.message?.take(240) ?: "Could not load this source."
                            }
                        }
                    },
                    onCancel = if (source != null) ({ editing = false }) else null,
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
                        Text(if (refreshing) "Refreshing…" else "Refresh catalogue")
                    }
                    Button(onClick = { editing = true }) {
                        Text("Source settings")
                    }
                }
                val uiLanguage by app.settings.uiLanguage.collectAsState(initial = "en")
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
                    }) { Text("Language: $uiLanguage") }
                    Button(onClick = {
                        scope.launch {
                            val current = source ?: return@launch
                            connectionStatus = when (val result = SourceTester.test(current)) {
                                is SourceTestResult.Ok -> "Connection works: ${result.live} channels, ${result.movies} movies, ${result.series} series."
                                is SourceTestResult.Failed -> result.detail ?: result.reason.name
                            }
                        }
                    }) { Text("Test connection") }
                    Button(onClick = {
                        val backup = SourceBackup.serialize(savedPlaylists)
                        context.startActivity(
                            Intent(Intent.ACTION_SEND).apply {
                                type = "application/json"
                                putExtra(Intent.EXTRA_TEXT, backup)
                            },
                        )
                    }) { Text("Export sources") }
                    Button(onClick = { backupImportLauncher.launch(arrayOf("application/json", "text/plain")) }) {
                        Text("Import sources")
                    }
                }
                connectionStatus?.let { Text(it, color = IptvPalette.TextSecondary) }
                backupMessage?.let { Text(it, color = IptvPalette.TextSecondary) }

                if (refreshing) {
                    val stageLabel = when (refreshProgress?.stage) {
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Downloading -> "Downloading playlist…"
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Live -> "Loading live channels…"
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Movies -> "Loading movies…"
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Series -> "Loading series…"
                        com.drift.iptvplayer.data.repo.ImportProgress.Stage.Saving -> "Saving catalogue…"
                        null -> "Preparing catalogue…"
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
                        "RECENTLY WATCHED",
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
                                        recent.channel.groupTitle ?: "Uncategorised",
                                        color = IptvPalette.TextSecondary,
                                        style = MaterialTheme.typography.bodySmall,
                                    )
                                    Button(onClick = { onPlay(recent.channel, 0L) }) {
                                        Text(if (selectedType == ContentType.TV.name) "Tune in" else "Watch again")
                                    }
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }
                if (selectedType == ContentType.SERIES.name && visibleRecentlyWatchedEpisodes.isNotEmpty()) {
                    Text(
                        "RECENTLY WATCHED",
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
                                        Text("Open series")
                                    }
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }

                if (selectedType == ContentType.MOVIE.name && visibleContinueWatchingMovies.isNotEmpty()) {
                    Text(
                        "CONTINUE WATCHING",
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
                                        Text("Continue")
                                    }
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(16.dp))
                }
                if (selectedType == ContentType.SERIES.name && visibleContinueWatchingEpisodes.isNotEmpty()) {
                    Text(
                        "CONTINUE WATCHING",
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
                                        Text("Continue series")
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
                        label = { Text("Favourites") },
                    )
                }
                Spacer(Modifier.height(12.dp))
                if (availableGroups.isNotEmpty()) {
                    Button(
                        onClick = { groupSearch = ""; showCategoryPicker = true },
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(if (selectedGroup == "All") "Choose category · ${availableGroups.size}" else selectedGroup)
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
                            Text("Choose a category", fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                            OutlinedTextField(
                                value = groupSearch,
                                onValueChange = { groupSearch = it },
                                label = { Text("Search categories") },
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
                                        label = { Text("All categories") },
                                    )
                                }
                                items(visibleGroups) { group ->
                                    FilterChip(
                                        selected = selectedGroup == group,
                                        onClick = { selectedGroup = group; showCategoryPicker = false },
                                        label = { Text(group) },
                                    )
                                }
                                if (visibleGroups.isEmpty()) {
                                    item { Text("No matching categories.", color = IptvPalette.TextSecondary) }
                                }
                            }
                        }
                    }
                }
                OutlinedTextField(
                    value = search,
                    onValueChange = { search = it },
                    label = { Text("Search catalogue") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth().testTag("mobile.search"),
                )
                if (search.isBlank() && recentSearches.isNotEmpty()) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("Recent searches", color = IptvPalette.TextSecondary, style = MaterialTheme.typography.labelMedium)
                            Spacer(Modifier.weight(1f))
                            FilterChip(
                                selected = false,
                                onClick = { scope.launch { app.settings.clearRecentSearches(profileId) } },
                                label = { Text("Clear") },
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
                    text = "${visibleChannels.size} items",
                    color = IptvPalette.TextSecondary,
                    style = MaterialTheme.typography.labelLarge,
                )
                Spacer(Modifier.height(8.dp))
                if (visibleChannels.isEmpty()) {
                    Text(
                        text = if (channels.isEmpty()) {
                            "Your catalogue is empty. Refresh your source to get started."
                        } else {
                            "No matching items."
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
                            Card(modifier = Modifier.fillMaxWidth()) {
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
                                                "NOW · ${it.title}",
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
                                                "NEXT · ${it.title}",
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
                                                Button(onClick = { selectedSeries = channel }) { Text("Open") }
                                            }
                                            channel.streamUrl != null -> {
                                                Button(onClick = { onPlay(channel, 0L) }) { Text("Play") }
                                            }
                                            else -> Text("Unavailable", color = IptvPalette.TextSecondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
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
        Text("Connect your IPTV source", fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
        Text(
            "DRIFT is a player only. Add a playlist or provider account that you are authorised to use.",
            color = IptvPalette.TextSecondary,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilterChip(selected = !useXtream && !useFile, onClick = { onTypeChanged(false) }, label = { Text("M3U URL") })
            FilterChip(selected = useFile, onClick = { onFileTypeChanged(true) }, label = { Text("M3U file") })
            FilterChip(selected = useXtream, onClick = { onTypeChanged(true) }, label = { Text("Xtream Codes") })
        }
        if (useFile) {
            Text(selectedFileLabel ?: "No playlist file selected", color = IptvPalette.TextSecondary)
            Button(onClick = onPickFile, modifier = Modifier.fillMaxWidth()) {
                Text(if (selectedFileLabel == null) "Choose M3U / M3U8 file" else "Choose a different file")
            }
            Text("The playlist is copied into DRIFT's private storage. Maximum file size: 50 MB.", color = IptvPalette.TextSecondary, style = MaterialTheme.typography.bodySmall)
        } else if (useXtream) {
            OutlinedTextField(
                value = server,
                onValueChange = onServerChanged,
                label = { Text("Server URL") },
                singleLine = true,
                keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(keyboardType = KeyboardType.Uri),
                modifier = Modifier.fillMaxWidth(),
            )
            OutlinedTextField(username, onUsernameChanged, label = { Text("Username") }, singleLine = true, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(
                value = password,
                onValueChange = onPasswordChanged,
                label = { Text("Password") },
                singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                modifier = Modifier.fillMaxWidth(),
            )
        } else {
            OutlinedTextField(
                value = playlistUrl,
                onValueChange = onPlaylistUrlChanged,
                label = { Text("M3U playlist URL") },
                singleLine = true,
                keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(keyboardType = KeyboardType.Uri),
                modifier = Modifier.fillMaxWidth(),
            )
        }
        OutlinedTextField(
            value = playlistName,
            onValueChange = onPlaylistNameChanged,
            label = { Text("Save as a new playlist (optional)") },
            placeholder = { Text("Leave blank to update the active playlist") },
            singleLine = true,
            enabled = savedPlaylistCount < 8 || playlistName.isNotBlank(),
            modifier = Modifier.fillMaxWidth(),
        )
        Text(
            if (savedPlaylistCount >= 8) "You have reached the eight-playlist limit. Update or delete a playlist to add another."
            else "Source credentials are encrypted on this device. Save a name above to add another playlist.",
            color = IptvPalette.TextSecondary,
            style = MaterialTheme.typography.bodySmall,
        )
        error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Button(onClick = onSave, enabled = !saving, modifier = Modifier.weight(1f)) {
                Text(if (saving) "Connecting…" else "Save and connect")
            }
            onCancel?.let { Button(onClick = it) { Text("Cancel") } }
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
                Button(onClick = onBack) { Text("Back") }
                Button(onClick = onToggleFavorite) {
                    Text(if (state.isFavorite) "Remove from My List" else "Add to My List")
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
                Text("Loading episodes…", color = IptvPalette.TextSecondary)
            }
            state.error?.let {
                Spacer(Modifier.height(8.dp))
                Text(it, color = MaterialTheme.colorScheme.error)
            }
            state.nextUp?.let { next ->
                Spacer(Modifier.height(12.dp))
                Button(onClick = { onPlayEpisode(next.episode, next.season, next.resumeMs) }) {
                    Text(if (next.isResume) "Continue watching" else "Play next episode")
                }
            }
        }
        if (state.seasons.isNotEmpty()) {
            item {
                Text("SEASONS", color = IptvPalette.TextSecondary, style = MaterialTheme.typography.labelLarge)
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
                            Text("Play")
                        }
                    }
                }
            }
        }
    }
}

private enum class MobilePinPrompt {
    Setup,
    ConfirmCurrentThenSetup,
    LeaveProfile,
    DisableKids,
    DeleteProfile,
    RemovePin,
}
