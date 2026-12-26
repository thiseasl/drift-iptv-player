package com.drift.iptvplayer.ui.categories

import com.drift.iptvplayer.data.DisplayNames
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.border
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.LiveTv
import androidx.compose.material.icons.filled.Movie
import androidx.compose.material.icons.filled.PowerSettingsNew
import androidx.compose.material.icons.filled.Radio
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.VideoLibrary
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.launch
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.media3.common.MediaItem
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.PlayerView
import androidx.tv.foundation.lazy.grid.TvGridCells
import androidx.tv.foundation.lazy.grid.TvLazyVerticalGrid
import androidx.tv.foundation.lazy.grid.items
import androidx.tv.foundation.lazy.list.TvLazyColumn
import androidx.tv.foundation.lazy.list.itemsIndexed
import androidx.tv.material3.MaterialTheme
import androidx.tv.material3.ClickableSurfaceDefaults
import androidx.tv.material3.Button
import androidx.tv.material3.ExperimentalTvMaterial3Api
import androidx.tv.material3.Surface
import androidx.tv.material3.Text
import coil.compose.AsyncImage
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.R
import com.drift.iptvplayer.data.Channel
import com.drift.iptvplayer.data.ContentType
import com.drift.iptvplayer.data.db.ProgrammeEntity
import com.drift.iptvplayer.ui.channels.CategoryItem
import com.drift.iptvplayer.ui.channels.ChannelsUiState
import com.drift.iptvplayer.ui.channels.PosterCard
import com.drift.iptvplayer.ui.common.DriftDeviceIdFooter
import com.drift.iptvplayer.ui.common.DriftExitConfirm
import com.drift.iptvplayer.ui.common.DriftIconSidebar
import com.drift.iptvplayer.ui.common.DriftLanguageGrid
import com.drift.iptvplayer.ui.common.DriftLoadingOverlay
import com.drift.iptvplayer.ui.common.DriftSearchKeyboard
import com.drift.iptvplayer.ui.common.DriftSettingsModal
import com.drift.iptvplayer.ui.common.DriftSidebarActions
import com.drift.iptvplayer.ui.common.formatEpgClock
import com.drift.iptvplayer.ui.theme.IptvPalette
import com.drift.iptvplayer.ui.theme.FocusStyle
import com.drift.iptvplayer.ui.theme.tvFocus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Browse every category of one content type: category list on the left, all of its items
 * in a lazy grid on the right. Unlike the home rails this has no per-rail or rail-count cap,
 * so nothing the provider offers is only reachable through search.
 */
@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
fun CategoriesScreen(
    type: ContentType,
    initialCategory: String?,
    radiosOnly: Boolean = false,
    onBack: () -> Unit,
    onOpen: (Channel, List<Channel>) -> Unit,
    onOpenType: (ContentType, Boolean) -> Unit = { _, _ -> },
    onOpenGuide: () -> Unit = {},
    onOpenSettings: () -> Unit = {},
    onExit: () -> Unit = onBack,
    vm: CategoriesViewModel = viewModel(key = "categories-${type.name}-$radiosOnly"),
) {
    LaunchedEffect(type, initialCategory, radiosOnly) { vm.load(type, initialCategory, radiosOnly) }
    val state by vm.state.collectAsState()
    var showExitConfirm by remember { mutableStateOf(false) }
    var searchOpen by remember { mutableStateOf(false) }
    var showSettingsModal by remember { mutableStateOf(false) }
    var showLanguageGrid by remember { mutableStateOf(false) }
    var showHelp by remember { mutableStateOf(false) }
    val kidsMode by IptvApp.get().kidsMode.collectAsState()
    val pinSet by IptvApp.get().settings.parentalPinSet.collectAsState(initial = false)
    val uiLanguage by IptvApp.get().settings.uiLanguage.collectAsState(initial = "en")
    val languageContext = LocalContext.current
    val scope = rememberCoroutineScope()
    BackHandler(enabled = true) {
        when {
            showSettingsModal -> showSettingsModal = false
            showLanguageGrid -> showLanguageGrid = false
            showHelp -> showHelp = false
            showExitConfirm -> showExitConfirm = false
            searchOpen || state.searchQuery.isNotBlank() -> {
                searchOpen = false
                vm.setSearchQuery("")
            }
            else -> onBack()
        }
    }

    val selectedFocus = remember { FocusRequester() }
    var focusedOnce = remember { booleanArrayOf(false) }
    LaunchedEffect(state.selected, state.categories.isNotEmpty()) {
        if (!focusedOnce[0] && state.selected != null) {
            androidx.compose.runtime.withFrameNanos { }
            if (runCatching { selectedFocus.requestFocus() }.isSuccess) focusedOnce[0] = true
        }
    }

    val titleRes = when (type) {
        ContentType.TV -> if (radiosOnly) R.string.tab_radios else R.string.tab_tv
        ContentType.MOVIE -> R.string.tab_movies
        ContentType.SERIES -> R.string.tab_series
    }

    Box(Modifier.fillMaxSize().background(IptvPalette.BackgroundDeep)) {
        Row(modifier = Modifier.fillMaxSize()) {
            DriftIconSidebar(
                actions = DriftSidebarActions(
                    onDashboard = onBack,
                    onFavourites = {
                        vm.select(if (type == ContentType.TV) ChannelsUiState.FAVORITES else ChannelsUiState.MY_LIST)
                    },
                    onFullScreen = {
                        state.items.firstOrNull { it.streamUrl != null }?.let { channel ->
                            onOpen(channel, state.items.filter { it.streamUrl != null })
                        }
                    },
                    onLock = onOpenSettings,
                    onSearch = { searchOpen = true },
                    onVoiceSearch = { searchOpen = true },
                    onReload = vm::refresh,
                    onSettings = { showSettingsModal = true },
                    onInformation = { showHelp = true },
                    onExit = { showExitConfirm = true },
                    favouritesSelected = state.selected == ChannelsUiState.FAVORITES || state.selected == ChannelsUiState.MY_LIST,
                    searchSelected = searchOpen,
                    locked = kidsMode && pinSet,
                ),
            )
            Column(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .padding(horizontal = 18.dp, vertical = 16.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().height(52.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    AsyncImage(
                        model = R.drawable.drift_logo,
                        contentDescription = stringResource(R.string.app_name),
                        contentScale = androidx.compose.ui.layout.ContentScale.Fit,
                        modifier = Modifier.size(48.dp),
                    )
                    Spacer(Modifier.width(12.dp))
                    Text(
                        text = stringResource(R.string.categories_title, stringResource(titleRes)),
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        color = IptvPalette.TextPrimary,
                    )
                    Spacer(Modifier.weight(1f))
                    DriftDeviceIdFooter()
                    Spacer(Modifier.width(12.dp))
                    Button(onClick = onBack) { Text("Back / Menu") }
                }
                if (searchOpen || state.searchQuery.isNotBlank()) {
                    Spacer(Modifier.height(8.dp))
                    DriftSearchKeyboard(
                        query = state.searchQuery,
                        onQueryChange = vm::setSearchQuery,
                    )
                }
                Spacer(Modifier.height(10.dp))
                Row(modifier = Modifier.fillMaxSize()) {
                    val selectedIndex = state.categories.indexOf(state.selected).coerceAtLeast(0)
                    val listState = remember(state.categories.isNotEmpty()) {
                        androidx.tv.foundation.lazy.list.TvLazyListState(selectedIndex, 0)
                    }
                    TvLazyColumn(
                        state = listState,
                        modifier = Modifier
                            .width(220.dp)
                            .fillMaxHeight()
                            .background(IptvPalette.SurfaceElevated, RoundedCornerShape(14.dp))
                            .padding(vertical = 8.dp),
                        verticalArrangement = Arrangement.spacedBy(2.dp),
                    ) {
                        itemsIndexed(state.categories, key = { _, c -> c }) { _, cat ->
                            val isSelected = cat == state.selected && state.searchQuery.isBlank()
                            Box(
                                modifier = if (isSelected) Modifier.focusRequester(selectedFocus) else Modifier,
                            ) {
                                CategoryItem(
                                    label = DisplayNames.clean(cat),
                                    selected = isSelected,
                                    onClick = { vm.select(cat) },
                                    total = state.categoryCounts[cat] ?: 0,
                                )
                            }
                        }
                    }
                    Spacer(Modifier.width(14.dp))
                    val playable = remember(state.items) { state.items.filter { it.streamUrl != null } }
                    if (type == ContentType.TV && state.items.isNotEmpty()) {
                        var focusedChannel by remember(state.selected, state.items) {
                            mutableStateOf(state.items.firstOrNull())
                        }
                        var previewPlaying by remember { mutableStateOf(false) }
                        TvLazyColumn(
                            modifier = Modifier.width(258.dp).fillMaxHeight()
                                .background(IptvPalette.SurfaceElevated, RoundedCornerShape(14.dp))
                                .padding(vertical = 6.dp),
                            verticalArrangement = Arrangement.spacedBy(3.dp),
                        ) {
                            itemsIndexed(state.items, key = { _, channel -> channel.id }) { index, channel ->
                                var focused by remember { mutableStateOf(false) }
                                val selected = focusedChannel?.id == channel.id
                                val shape = RoundedCornerShape(8.dp)
                                Surface(
                                    onClick = {
                                        focusedChannel = channel
                                        previewPlaying = channel.streamUrl != null
                                    },
                                    modifier = Modifier.fillMaxWidth()
                                        .onFocusChanged { focusState ->
                                            focused = focusState.isFocused
                                            if (focused) {
                                                focusedChannel = channel
                                                previewPlaying = channel.streamUrl != null
                                            }
                                        }
                                        .border(1.dp, if (focused) IptvPalette.Accent else Color.Transparent, shape)
                                        .tvFocus(focused, shape, FocusStyle.ChipScale),
                                    shape = ClickableSurfaceDefaults.shape(shape),
                                    colors = ClickableSurfaceDefaults.colors(
                                        containerColor = if (selected) IptvPalette.AccentSoft else Color.Transparent,
                                        contentColor = if (selected) Color(0xFF080B18) else IptvPalette.TextPrimary,
                                        focusedContainerColor = IptvPalette.AccentSoft,
                                        focusedContentColor = Color(0xFF080B18),
                                    ),
                                    scale = ClickableSurfaceDefaults.scale(focusedScale = 1f),
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth().height(46.dp).padding(horizontal = 8.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        AsyncImage(
                                            model = channel.logoUrl,
                                            contentDescription = null,
                                            modifier = Modifier.width(42.dp).height(32.dp),
                                        )
                                        Text(
                                            text = channel.name,
                                            modifier = Modifier.weight(1f).padding(start = 8.dp),
                                            style = MaterialTheme.typography.bodySmall,
                                            color = if (focused) Color.White else IptvPalette.TextPrimary,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                        Text(
                                            text = "${index + 1}",
                                            style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                                            color = Color.White,
                                            modifier = Modifier
                                                .background(IptvPalette.Accent, RoundedCornerShape(999.dp))
                                                .padding(horizontal = 8.dp, vertical = 3.dp),
                                        )
                                    }
                                }
                            }
                        }
                        Spacer(Modifier.width(14.dp))
                        LivePreviewPane(
                            preview = focusedChannel,
                            previewPlaying = previewPlaying,
                            playable = playable,
                            favorite = focusedChannel?.id in state.favoriteIds,
                            onPlay = { channel -> onOpen(channel, playable) },
                            onMiniPlayer = { previewPlaying = focusedChannel?.streamUrl != null },
                            onToggleFavorite = { focusedChannel?.id?.let(vm::toggleFavorite) },
                            onBack = onBack,
                            onOpenGuide = onOpenGuide,
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                        )
                    } else if (!state.loading && state.items.isEmpty()) {
                        Box(Modifier.weight(1f).fillMaxHeight(), contentAlignment = Alignment.Center) {
                            Text(
                                text = stringResource(R.string.categories_empty),
                                style = MaterialTheme.typography.titleMedium,
                                color = IptvPalette.TextSecondary,
                            )
                        }
                    } else androidx.compose.runtime.key(state.selected to state.searchQuery) {
                        TvLazyVerticalGrid(
                            columns = if (type == ContentType.TV) TvGridCells.Adaptive(220.dp) else TvGridCells.Adaptive(148.dp),
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                            contentPadding = PaddingValues(top = 12.dp, bottom = 48.dp, start = 12.dp, end = 12.dp),
                            horizontalArrangement = Arrangement.spacedBy(16.dp),
                            verticalArrangement = Arrangement.spacedBy(20.dp),
                        ) {
                            items(state.items, key = { it.id }) { channel ->
                                PosterCard(
                                    channel = channel,
                                    progressFraction = null,
                                    onClick = { onOpen(channel, playable) },
                                )
                            }
                        }
                    }
                }
            }
        }
        if (state.loading) {
            DriftLoadingOverlay(progress = null, onCancel = onBack)
        }
        if (showExitConfirm) {
            DriftExitConfirm(onStay = { showExitConfirm = false }, onExit = onExit)
        }
        if (showSettingsModal) {
            DriftSettingsModal(
                onClose = { showSettingsModal = false },
                onLanguage = { showLanguageGrid = true },
                onChangePlaylist = {
                    showSettingsModal = false
                    onOpenSettings()
                },
                onPremium = {
                    showSettingsModal = false
                    onOpenSettings()
                },
            )
        }
        if (showLanguageGrid) {
            DriftLanguageGrid(
                selected = uiLanguage,
                onSelect = { code ->
                    scope.launch {
                        IptvApp.get().settings.setUiLanguage(code)
                        (languageContext as? android.app.Activity)?.recreate()
                    }
                },
                onClose = { showLanguageGrid = false },
            )
        }
        if (showHelp) {
            Box(
                modifier = Modifier.fillMaxSize().background(Color(0xCC080B18)),
                contentAlignment = Alignment.Center,
            ) {
                Column(
                    modifier = Modifier
                        .width(520.dp)
                        .background(IptvPalette.SurfaceElevated, RoundedCornerShape(18.dp))
                        .padding(24.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    androidx.tv.material3.Text("DRIFT Help", color = Color.White)
                    androidx.tv.material3.Text(stringResource(R.string.settings_help_body), color = IptvPalette.TextSecondary)
                    Button(onClick = { showHelp = false }) { androidx.tv.material3.Text("Close") }
                }
            }
        }
    }
}

@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
private fun LivePreviewPane(
    preview: Channel?,
    previewPlaying: Boolean,
    playable: List<Channel>,
    favorite: Boolean,
    onPlay: (Channel) -> Unit,
    onMiniPlayer: () -> Unit,
    onToggleFavorite: () -> Unit,
    onBack: () -> Unit,
    onOpenGuide: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    var nowProgramme by remember { mutableStateOf<ProgrammeEntity?>(null) }
    var nextProgramme by remember { mutableStateOf<ProgrammeEntity?>(null) }
    LaunchedEffect(preview?.epgChannelId) {
        nowProgramme = null
        nextProgramme = null
        val key = preview?.epgChannelId?.takeIf { it.isNotBlank() } ?: return@LaunchedEffect
        val now = System.currentTimeMillis()
        val programmes = withContext(Dispatchers.IO) {
            IptvApp.get().database.channelDao().programmesForKeys(listOf(key), now - 6 * 60 * 60 * 1000, now + 24 * 60 * 60 * 1000)
        }
        nowProgramme = programmes.firstOrNull { it.startMs <= now && it.stopMs > now }
        nextProgramme = programmes.filter { it.startMs > now }.minByOrNull { it.startMs }
    }
    val player = remember(preview?.id, previewPlaying) {
        val url = preview?.streamUrl
        if (!previewPlaying || url.isNullOrBlank()) null
        else ExoPlayer.Builder(context).build().apply {
            setMediaItem(MediaItem.fromUri(url))
            prepare()
            playWhenReady = true
        }
    }
    DisposableEffect(player) {
        onDispose { player?.release() }
    }
    Column(
        modifier = modifier,
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(
            modifier = Modifier.weight(1f).fillMaxWidth()
                .background(IptvPalette.BackgroundDeep, RoundedCornerShape(14.dp)),
            contentAlignment = Alignment.Center,
        ) {
            if (player != null) {
                AndroidView(
                    factory = { viewContext ->
                        PlayerView(viewContext).apply {
                            this.player = player
                            useController = false
                        }
                    },
                    modifier = Modifier.fillMaxSize(),
                )
                Text(
                    text = "PLAYING",
                    color = Color.White,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier
                        .align(Alignment.TopStart)
                        .padding(10.dp)
                        .background(Color(0xCC1B8A4A), RoundedCornerShape(6.dp))
                        .padding(horizontal = 8.dp, vertical = 4.dp),
                )
            } else if (!preview?.logoUrl.isNullOrBlank()) {
                AsyncImage(
                    model = preview?.logoUrl,
                    contentDescription = preview?.name,
                    modifier = Modifier.fillMaxSize().padding(28.dp),
                )
            } else {
                AsyncImage(
                    model = R.drawable.drift_logo,
                    contentDescription = stringResource(R.string.app_name),
                    contentScale = androidx.compose.ui.layout.ContentScale.Fit,
                    modifier = Modifier.size(160.dp),
                )
            }
        }
        Text(
            text = preview?.name ?: stringResource(R.string.categories_empty),
            style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
            color = IptvPalette.TextPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        nowProgramme?.let {
            Text(
                text = "Now ${formatEpgClock(it.startMs)}–${formatEpgClock(it.stopMs)}  ${it.title}",
                style = MaterialTheme.typography.bodyMedium,
                color = IptvPalette.AccentSoft,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
        nextProgramme?.let {
            Text(
                text = "Next ${formatEpgClock(it.startMs)}  ${it.title}",
                style = MaterialTheme.typography.bodySmall,
                color = IptvPalette.TextSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
        if (preview?.archiveDays ?: 0 > 0) {
            Button(onClick = onOpenGuide, modifier = Modifier.fillMaxWidth().height(44.dp)) {
                Text("Catch Up")
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            Button(
                onClick = onMiniPlayer,
                enabled = preview?.streamUrl != null,
                modifier = Modifier.weight(1f).height(48.dp),
            ) { Text("Mini player") }
            Button(
                onClick = { preview?.let { if (it.streamUrl != null) onPlay(it) } },
                enabled = preview?.streamUrl != null,
                modifier = Modifier.weight(1f).height(48.dp),
            ) { Text("Full screen") }
            Button(onClick = onToggleFavorite, modifier = Modifier.weight(1f).height(48.dp)) {
                Text(if (favorite) "★ Saved" else "☆ Favourite")
            }
        }
        Button(onClick = onBack, modifier = Modifier.fillMaxWidth().height(48.dp)) {
            Text("Back / Menu")
        }
    }
}

@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
private fun RailIcon(icon: ImageVector, label: String, selected: Boolean, onClick: () -> Unit) {
    var focused by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(999.dp)
    Surface(
        onClick = onClick,
        modifier = Modifier
            .size(44.dp)
            .onFocusChanged { focused = it.isFocused }
            .border(1.dp, if (selected || focused) IptvPalette.AccentSoft else Color.White.copy(alpha = 0.18f), shape),
        shape = ClickableSurfaceDefaults.shape(shape),
        colors = ClickableSurfaceDefaults.colors(
            containerColor = if (selected) IptvPalette.AccentSoft.copy(alpha = 0.25f) else Color.White.copy(alpha = 0.08f),
            contentColor = Color.White,
            focusedContainerColor = IptvPalette.AccentSoft,
            focusedContentColor = Color(0xFF080B18),
        ),
        scale = ClickableSurfaceDefaults.scale(focusedScale = 1f),
    ) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Icon(icon, contentDescription = label, tint = if (focused) Color(0xFF080B18) else Color.White, modifier = Modifier.size(22.dp))
        }
    }
}
