package com.drift.iptvplayer.mobile

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.media3.common.MediaItem
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.PlayerView
import coil.compose.AsyncImage
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.data.ContentType
import com.drift.iptvplayer.data.db.ChannelEntity
import com.drift.iptvplayer.data.db.ProgrammeEntity
import com.drift.iptvplayer.ui.common.DriftIconSidebar
import com.drift.iptvplayer.ui.common.DriftSidebarActions
import com.drift.iptvplayer.ui.common.formatEpgClock
import com.drift.iptvplayer.ui.theme.IptvPalette
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
internal fun MobileLibraryPane(
    selectedType: String,
    radiosOnly: Boolean,
    groups: List<String>,
    selectedGroup: String,
    onSelectGroup: (String) -> Unit,
    search: String,
    onSearch: (String) -> Unit,
    searchOpen: Boolean,
    favoritesOnly: Boolean,
    onToggleFavoritesOnly: () -> Unit,
    channels: List<ChannelEntity>,
    favoriteIds: Set<String>,
    programmesByEpgKey: Map<String, List<ProgrammeEntity>>,
    epgNow: Long,
    miniChannel: ChannelEntity?,
    locked: Boolean,
    onSelectChannel: (ChannelEntity) -> Unit,
    onOpenSeries: (ChannelEntity) -> Unit,
    onToggleFavorite: (ChannelEntity) -> Unit,
    onPlay: (ChannelEntity, Long) -> Unit,
    onCatchUp: (ChannelEntity) -> Unit,
    onBackToHome: () -> Unit,
    onBackMini: () -> Unit,
    onReload: () -> Unit,
    onSettings: () -> Unit,
    onInformation: () -> Unit,
    onLock: () -> Unit,
    onVoiceSearch: () -> Unit,
    onToggleSearch: () -> Unit,
    onExit: () -> Unit,
) {
    var preview by remember(selectedType, selectedGroup, channels) { mutableStateOf(channels.firstOrNull()) }
    var movieResumeMs by remember { mutableLongStateOf(0L) }
    LaunchedEffect(preview?.id) {
        movieResumeMs = 0L
        val id = preview?.id ?: return@LaunchedEffect
        if (preview?.type == ContentType.MOVIE.name) {
            movieResumeMs = withContext(Dispatchers.IO) {
                IptvApp.get().database.channelDao()
                    .getProgress(IptvApp.get().activeProfileId.value, id)
                    ?.positionMs ?: 0L
            }
        }
    }
    val counts = remember(channels, groups) {
        groups.associateWith { group -> channels.count { it.groupTitle?.trim() == group } }
    }
    val active = miniChannel ?: preview

    Row(Modifier.fillMaxSize()) {
        DriftIconSidebar(
            actions = DriftSidebarActions(
                onDashboard = onBackToHome,
                onFavourites = onToggleFavoritesOnly,
                onFullScreen = { active?.let { if (it.streamUrl != null) onPlay(it, 0L) } },
                onLock = onLock,
                onSearch = onToggleSearch,
                onVoiceSearch = onVoiceSearch,
                onReload = onReload,
                onSettings = onSettings,
                onInformation = onInformation,
                onExit = onExit,
                favouritesSelected = favoritesOnly,
                searchSelected = searchOpen,
                locked = locked,
            ),
        )
        Column(Modifier.weight(1f).fillMaxHeight().padding(10.dp)) {
            if (searchOpen || search.isNotBlank()) {
                OutlinedTextField(
                    value = search,
                    onValueChange = onSearch,
                    label = { Text("Search") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth().testTag("mobile.search"),
                )
                Spacer(Modifier.height(8.dp))
            }
            Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                LazyColumn(
                    modifier = Modifier
                        .width(210.dp)
                        .fillMaxHeight()
                        .background(IptvPalette.SurfaceElevated, RoundedCornerShape(12.dp))
                        .padding(8.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    item {
                        CategoryRow("All", channels.size, selectedGroup == "All") { onSelectGroup("All") }
                    }
                    items(groups, key = { it }) { group ->
                        CategoryRow(group, counts[group] ?: 0, selectedGroup == group) { onSelectGroup(group) }
                    }
                }
                if (selectedType == ContentType.TV.name) {
                    LazyColumn(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight()
                            .background(IptvPalette.SurfaceElevated, RoundedCornerShape(12.dp))
                            .padding(6.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        itemsIndexed(channels, key = { _, channel -> channel.id }) { index, channel ->
                            val selected = preview?.id == channel.id || miniChannel?.id == channel.id
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .heightIn(min = 48.dp)
                                    .background(
                                        if (selected) IptvPalette.AccentSoft else Color.Transparent,
                                        RoundedCornerShape(8.dp),
                                    )
                                    .clickable {
                                        preview = channel
                                        onSelectChannel(channel)
                                    }
                                    .padding(horizontal = 8.dp, vertical = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                channel.logoUrl?.takeIf { it.isNotBlank() }?.let {
                                    AsyncImage(model = it, contentDescription = null, modifier = Modifier.width(36.dp).height(28.dp))
                                }
                                Text(
                                    channel.name,
                                    color = if (selected) Color(0xFF080B18) else Color.White,
                                    modifier = Modifier.weight(1f).padding(horizontal = 8.dp),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    "${index + 1}",
                                    color = Color.White,
                                    fontWeight = FontWeight.Bold,
                                    modifier = Modifier
                                        .background(IptvPalette.Accent, RoundedCornerShape(999.dp))
                                        .padding(horizontal = 8.dp, vertical = 2.dp),
                                )
                            }
                        }
                    }
                    MobilePreviewPane(
                        channel = active,
                        playing = miniChannel != null,
                        programmes = active?.epgChannelId?.let { programmesByEpgKey[it] }.orEmpty(),
                        epgNow = epgNow,
                        favorite = active?.id in favoriteIds,
                        movieResumeMs = 0L,
                        radiosOnly = radiosOnly,
                        onFavorite = { active?.let(onToggleFavorite) },
                        onPlay = { channel, resume -> onPlay(channel, resume) },
                        onMiniPlayer = {
                            active?.let { channel ->
                                if (channel.streamUrl != null) onSelectChannel(channel)
                            }
                        },
                        onCatchUp = { active?.let(onCatchUp) },
                        onBackMini = onBackMini,
                        onOpenSeries = onOpenSeries,
                    )
                } else {
                    LazyVerticalGrid(
                        columns = GridCells.Adaptive(128.dp),
                        modifier = Modifier.weight(1f).fillMaxHeight(),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        items(channels, key = { it.id }) { channel ->
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable {
                                        preview = channel
                                        if (channel.type == ContentType.SERIES.name) onOpenSeries(channel)
                                    }
                                    .background(
                                        if (preview?.id == channel.id) IptvPalette.SurfaceElevated else Color.Transparent,
                                        RoundedCornerShape(10.dp),
                                    )
                                    .padding(6.dp),
                            ) {
                                AsyncImage(
                                    model = channel.logoUrl,
                                    contentDescription = channel.name,
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier.fillMaxWidth().height(160.dp).background(IptvPalette.BackgroundDeep, RoundedCornerShape(8.dp)),
                                )
                                Text(channel.name, color = Color.White, maxLines = 2, overflow = TextOverflow.Ellipsis, fontSize = 13.sp)
                            }
                        }
                    }
                    MobilePreviewPane(
                        channel = preview,
                        playing = false,
                        programmes = emptyList(),
                        epgNow = epgNow,
                        favorite = preview?.id in favoriteIds,
                        movieResumeMs = movieResumeMs,
                        radiosOnly = false,
                        onFavorite = { preview?.let(onToggleFavorite) },
                        onPlay = { channel, resume -> onPlay(channel, resume) },
                        onMiniPlayer = {
                            preview?.let { channel ->
                                if (channel.streamUrl != null) onSelectChannel(channel)
                            }
                        },
                        onCatchUp = {},
                        onBackMini = onBackToHome,
                        onOpenSeries = onOpenSeries,
                    )
                }
            }
        }
    }
}

@Composable
private fun CategoryRow(label: String, total: Int, selected: Boolean, onClick: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .border(1.dp, if (selected) IptvPalette.AccentSoft else Color.Transparent, RoundedCornerShape(8.dp))
            .background(if (selected) IptvPalette.AccentSoft else Color.Transparent, RoundedCornerShape(8.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 8.dp),
    ) {
        Text(label, color = if (selected) Color(0xFF080B18) else Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis, fontWeight = FontWeight.SemiBold)
        Text("Total: $total", color = if (selected) Color(0xFF080B18) else IptvPalette.TextSecondary, fontSize = 12.sp)
    }
}

@Composable
private fun MobilePreviewPane(
    channel: ChannelEntity?,
    playing: Boolean,
    programmes: List<ProgrammeEntity>,
    epgNow: Long,
    favorite: Boolean,
    movieResumeMs: Long,
    radiosOnly: Boolean,
    onFavorite: () -> Unit,
    onPlay: (ChannelEntity, Long) -> Unit,
    onMiniPlayer: () -> Unit,
    onCatchUp: () -> Unit,
    onBackMini: () -> Unit,
    onOpenSeries: (ChannelEntity) -> Unit,
) {
    val context = LocalContext.current
    val current = programmes.firstOrNull { it.startMs <= epgNow && it.stopMs > epgNow }
    val next = programmes.filter { it.startMs > epgNow }.minByOrNull { it.startMs }
    val player = remember(channel?.id, playing) {
        val url = channel?.streamUrl
        if (!playing || url.isNullOrBlank()) null
        else ExoPlayer.Builder(context).build().apply {
            setMediaItem(MediaItem.fromUri(url))
            prepare()
            playWhenReady = true
        }
    }
    DisposableEffect(player) { onDispose { player?.release() } }

    Column(
        modifier = Modifier.width(280.dp).fillMaxHeight(),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(
            modifier = Modifier.fillMaxWidth().height(160.dp).background(Color.Black, RoundedCornerShape(12.dp)),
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
                        .padding(8.dp)
                        .background(Color(0xCC1B8A4A), RoundedCornerShape(6.dp))
                        .padding(horizontal = 8.dp, vertical = 4.dp),
                )
            } else {
                AsyncImage(
                    model = channel?.logoUrl,
                    contentDescription = channel?.name,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.fillMaxSize().padding(12.dp),
                )
            }
        }
        Text(channel?.name ?: "Select an item", color = Color.White, fontWeight = FontWeight.Bold, maxLines = 2)
        current?.let {
            Text("Now ${formatEpgClock(it.startMs)}  ${it.title}", color = IptvPalette.AccentSoft, maxLines = 2, fontSize = 13.sp)
        }
        next?.let {
            Text("Next ${formatEpgClock(it.startMs)}  ${it.title}", color = IptvPalette.TextSecondary, maxLines = 1, fontSize = 12.sp)
        }
        if ((channel?.archiveDays ?: 0) > 0) {
            Button(onClick = onCatchUp, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
                Text("Catch Up")
            }
        }
        if (channel?.type == ContentType.SERIES.name) {
            Button(onClick = { channel.let(onOpenSeries) }, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
                Text("Seasons / Episodes")
            }
        } else if (channel?.streamUrl != null) {
            if (channel.type == ContentType.MOVIE.name && movieResumeMs > 0L) {
                Button(onClick = { onPlay(channel, movieResumeMs) }, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
                    Text("Continue")
                }
                Button(onClick = { onPlay(channel, 0L) }, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
                    Text("Play from beginning")
                }
            } else {
                Button(onClick = onMiniPlayer, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
                    Text("Mini player")
                }
                Button(onClick = { onPlay(channel, 0L) }, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
                    Text(if (playing) "Enlarge" else "Play")
                }
            }
        }
        Button(onClick = onFavorite, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp), enabled = channel != null) {
            Text(if (favorite) "★ Saved" else "☆ Favourite")
        }
        Button(onClick = onBackMini, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
            Text("Back / Menu")
        }
        if (radiosOnly) {
            Text("Radio stations from this playlist", color = IptvPalette.TextSecondary, fontSize = 12.sp)
        }
    }
}
