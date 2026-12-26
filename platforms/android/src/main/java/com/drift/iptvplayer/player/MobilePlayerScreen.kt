package com.drift.iptvplayer.player

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FastForward
import androidx.compose.material.icons.filled.FastRewind
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Subtitles
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.media3.common.text.Cue
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import com.drift.iptvplayer.R
import com.drift.iptvplayer.ui.common.DriftPlayerRail
import com.drift.iptvplayer.ui.theme.IptvPalette
import kotlinx.coroutines.delay

/**
 * Touch-first playback surface used by Android phones and tablets. It shares the same
 * ExoPlayer instance and callbacks as the TV screen, while replacing D-pad-sized controls
 * with familiar touch controls and bottom sheets.
 */
@OptIn(ExperimentalMaterial3Api::class, UnstableApi::class)
@Composable
fun MobilePlayerScreen(
    playerProvider: () -> ExoPlayer?,
    aspectMode: AspectMode,
    banner: BannerInfo?,
    errorState: ErrorState?,
    tracksOverlayVisible: Boolean,
    tracksSnapshot: TracksSnapshot,
    controllerVisible: Boolean,
    subtitleDelayMs: Long,
    displayedCues: List<Cue>,
    statsOverlayVisible: Boolean,
    statsSnapshot: StatsSnapshot?,
    nextEpisode: NextEpisodeInfo?,
    controls: ControlsUi?,
    channelList: ChannelListUi?,
    onPlayPause: () -> Unit,
    onSeekBy: (Long) -> Unit,
    onSeekTo: (Long) -> Unit,
    onOpenTracks: () -> Unit,
    onCloseTracks: () -> Unit,
    onOpenChannelList: () -> Unit,
    onCloseChannelList: () -> Unit,
    onStartOver: () -> Unit,
    onPreviousChannel: () -> Unit,
    onNextEpisode: () -> Unit,
    onShowControls: () -> Unit,
    onControlsInteraction: () -> Unit,
    onSelectAspect: (AspectMode) -> Unit,
    playbackSpeed: Float = 1.0f,
    onSelectPlaybackSpeed: (Float) -> Unit = {},
    onSelectAudio: (trackIndex: Int, groupIndex: Int) -> Unit,
    onSelectSubtitle: (trackIndex: Int?, groupIndex: Int?) -> Unit,
    onChangeSubtitleDelay: (Long) -> Unit,
    onLoadSubtitleFile: () -> Unit = {},
    onRetryStream: () -> Unit,
    onSkipError: () -> Unit,
    onExitOnError: () -> Unit,
    onPlayNextEpisodeNow: () -> Unit,
    onCancelNextEpisode: () -> Unit,
    onSelectChannelGroup: (Int) -> Unit,
    onZapFromList: (ChannelGroup, com.drift.iptvplayer.data.Channel) -> Unit,
    onPlayerViewReady: (PlayerView) -> Unit,
    favorite: Boolean = false,
    onReturn: () -> Unit = {},
    onToggleFavorite: () -> Unit = {},
    onCycleAspect: () -> Unit = {},
) {
    var positionMs by remember { mutableLongStateOf(0L) }
    var durationMs by remember { mutableLongStateOf(0L) }
    var isPlaying by remember { mutableStateOf(false) }
    var isSeeking by remember { mutableStateOf(false) }
    var aspectMenuExpanded by remember { mutableStateOf(false) }
    var speedMenuExpanded by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        while (true) {
            playerProvider()?.let { player ->
                if (!isSeeking) positionMs = player.currentPosition.coerceAtLeast(0L)
                durationMs = player.duration.takeIf { it > 0L } ?: 0L
                isPlaying = player.isPlaying
            }
            delay(500L)
        }
    }

    Box(modifier = Modifier.fillMaxSize().background(Color.Black)) {
        AndroidView(
            modifier = Modifier.fillMaxSize(),
            factory = { context ->
                PlayerView(context).apply {
                    useController = false
                    controllerAutoShow = false
                    setShowBuffering(PlayerView.SHOW_BUFFERING_WHEN_PLAYING)
                    subtitleView?.visibility = android.view.View.INVISIBLE
                    resizeMode = aspectMode.toResizeMode()
                    onPlayerViewReady(this)
                }
            },
            update = { view ->
                view.player = playerProvider()
                view.resizeMode = aspectMode.toResizeMode()
            },
        )

        // Tapping the video reveals controls after their inactivity timeout has hidden them.
        Box(
            modifier = Modifier
                .fillMaxSize()
                .pointerInput(controllerVisible) {
                    detectTapGestures(
                        onTap = {
                            if (controllerVisible) onControlsInteraction() else onShowControls()
                        },
                    )
                },
        )

        val subtitleText = displayedCues.mapNotNull { cue ->
            cue.text?.toString()?.takeIf { it.isNotBlank() }
        }.joinToString("\n")
        if (subtitleText.isNotBlank()) {
            Text(
                text = subtitleText,
                color = Color.White,
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(start = 24.dp, end = 24.dp, bottom = if (controllerVisible) 190.dp else 48.dp)
                    .background(Color.Black.copy(alpha = 0.62f), MaterialTheme.shapes.small)
                    .padding(horizontal = 12.dp, vertical = 6.dp),
            )
        }

        if (controllerVisible) {
            Box(
                modifier = Modifier.fillMaxSize().background(
                    Brush.verticalGradient(
                        0f to Color.Black.copy(alpha = 0.68f),
                        0.24f to Color.Transparent,
                        0.62f to Color.Transparent,
                        1f to Color.Black.copy(alpha = 0.82f),
                    ),
                ),
            )
            Column(
                modifier = Modifier.align(Alignment.TopStart).fillMaxWidth().padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(3.dp),
            ) {
                Text(
                    controls?.title ?: banner?.channel?.name ?: "DRIFT",
                    color = Color.White,
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                controls?.subtitle?.takeIf { it.isNotBlank() }?.let {
                    Text(it, color = Color.White.copy(alpha = 0.72f), style = MaterialTheme.typography.bodySmall)
                }
                banner?.let { info ->
                    val channelNumber = info.channelNumber?.let { "%03d".format(it) }
                    val details = listOfNotNull(channelNumber, info.nowPlaying, info.next?.let { "Next: $it" })
                    if (details.isNotEmpty()) {
                        Text(
                            details.joinToString(" · "),
                            color = Color.White.copy(alpha = 0.78f),
                            style = MaterialTheme.typography.labelSmall,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
            }

            Column(
                modifier = Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(horizontal = 16.dp, vertical = 18.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (controls?.isLive != true && durationMs > 0L) {
                    Slider(
                        value = positionMs.coerceIn(0L, durationMs).toFloat(),
                        onValueChange = {
                            isSeeking = true
                            positionMs = it.toLong()
                        },
                        onValueChangeFinished = {
                            onSeekTo(positionMs.coerceIn(0L, durationMs))
                            isSeeking = false
                            onControlsInteraction()
                        },
                        valueRange = 0f..durationMs.toFloat().coerceAtLeast(1f),
                    )
                    Row(horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                        Text(formatClock(positionMs), color = Color.White, style = MaterialTheme.typography.labelSmall)
                        Text("-${formatClock((durationMs - positionMs).coerceAtLeast(0L))}", color = Color.White.copy(alpha = 0.72f), style = MaterialTheme.typography.labelSmall)
                    }
                } else if (controls?.isLive == true) {
                    Text(stringResource(R.string.player_live), color = IptvPalette.Accent, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelMedium)
                }

                Row(
                    modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (controls?.isLive != true) {
                        IconButton(onClick = { onSeekBy(-10_000L); onControlsInteraction() }) {
                            Icon(Icons.Filled.FastRewind, contentDescription = stringResource(R.string.mobile_back_10), tint = Color.White)
                        }
                    }
                    IconButton(onClick = { onPlayPause(); onControlsInteraction() }, modifier = Modifier.size(56.dp)) {
                        Icon(
                            if (isPlaying) Icons.Filled.Pause else Icons.Filled.PlayArrow,
                            contentDescription = stringResource(if (isPlaying) R.string.player_pause else R.string.player_play),
                            tint = Color.White,
                            modifier = Modifier.size(36.dp),
                        )
                    }
                    if (controls?.isLive != true) {
                        IconButton(onClick = { onSeekBy(30_000L); onControlsInteraction() }) {
                            Icon(Icons.Filled.FastForward, contentDescription = stringResource(R.string.mobile_forward_30), tint = Color.White)
                        }
                    }
                    IconButton(onClick = { onOpenTracks(); onControlsInteraction() }) {
                        Icon(Icons.Filled.Subtitles, contentDescription = stringResource(R.string.player_tracks), tint = Color.White)
                    }
                    if (controls?.isLive == true) {
                        TextButton(onClick = { onOpenChannelList(); onControlsInteraction() }) {
                            Text(stringResource(R.string.mobile_channels))
                        }
                        if (controls.hasPreviousChannel) {
                            TextButton(onClick = { onPreviousChannel(); onControlsInteraction() }) {
                                Text(stringResource(R.string.mobile_last))
                            }
                        }
                        if (controls.canStartOver) {
                            TextButton(onClick = { onStartOver(); onControlsInteraction() }) {
                                Text(stringResource(R.string.player_start_over))
                            }
                        }
                    } else if (controls?.hasNextEpisode == true) {
                        TextButton(onClick = { onNextEpisode(); onControlsInteraction() }) {
                            Text(stringResource(R.string.player_next_episode))
                        }
                    }
                    Box {
                        TextButton(onClick = { aspectMenuExpanded = true; onControlsInteraction() }) {
                            Text(stringResource(R.string.player_aspect_title))
                        }
                        DropdownMenu(expanded = aspectMenuExpanded, onDismissRequest = { aspectMenuExpanded = false }) {
                            AspectMode.entries.forEach { mode ->
                                DropdownMenuItem(
                                    text = { Text(stringResource(when (mode) {
                                        AspectMode.FILL -> R.string.player_aspect_fill
                                        AspectMode.ZOOM -> R.string.player_aspect_zoom
                                        else -> R.string.player_aspect_fit
                                    })) },
                                    onClick = {
                                        onSelectAspect(mode)
                                        aspectMenuExpanded = false
                                    },
                                )
                            }
                        }
                    }
                    Box {
                        TextButton(onClick = { speedMenuExpanded = true; onControlsInteraction() }) {
                            Text("${playbackSpeed}x")
                        }
                        DropdownMenu(expanded = speedMenuExpanded, onDismissRequest = { speedMenuExpanded = false }) {
                            listOf(0.75f, 1.0f, 1.25f, 1.5f, 2.0f).forEach { speed ->
                                DropdownMenuItem(
                                    text = { Text("${speed}x") },
                                    onClick = {
                                        onSelectPlaybackSpeed(speed)
                                        speedMenuExpanded = false
                                    },
                                )
                            }
                        }
                    }
                }
            }
            DriftPlayerRail(
                isLive = controls?.isLive == true,
                favorite = favorite,
                onReturn = onReturn,
                onChannels = onOpenChannelList,
                onFavourite = onToggleFavorite,
                onVideoSize = onCycleAspect,
                onReplay = {
                    if (controls?.isLive == true) onStartOver() else onSeekTo(0L)
                    onControlsInteraction()
                },
                onSubtitles = onOpenTracks,
                modifier = Modifier.align(Alignment.CenterStart).padding(start = 12.dp),
            )
        }

        if (statsOverlayVisible && statsSnapshot != null) {
            Card(modifier = Modifier.align(Alignment.TopEnd).padding(16.dp)) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(stringResource(R.string.player_stats_title), fontWeight = FontWeight.Bold)
                    Text("${statsSnapshot.resolution} · ${statsSnapshot.codec}")
                    Text(stringResource(R.string.player_stats_bitrate, statsSnapshot.bitrate))
                    Text("${stringResource(R.string.player_stats_buffer, "${statsSnapshot.bufferMs} ms")} · ${stringResource(R.string.player_stats_dropped, statsSnapshot.droppedFrames)}")
                }
            }
        }

        nextEpisode?.let { next ->
            Card(modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = if (controllerVisible) 205.dp else 24.dp).padding(horizontal = 16.dp)) {
                Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("${stringResource(R.string.player_next_episode_title)}: ${next.nextName}", fontWeight = FontWeight.Bold)
                    Text(stringResource(R.string.player_next_episode_in, next.secondsRemaining))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(onClick = onPlayNextEpisodeNow) { Text(stringResource(R.string.player_next_episode_now)) }
                        TextButton(onClick = onCancelNextEpisode) { Text(stringResource(R.string.mobile_cancel)) }
                    }
                }
            }
        }
    }

    if (tracksOverlayVisible) {
        MobileTracksSheet(
            snapshot = tracksSnapshot,
            subtitleDelayMs = subtitleDelayMs,
            onSelectAudio = onSelectAudio,
            onSelectSubtitle = onSelectSubtitle,
            onChangeSubtitleDelay = onChangeSubtitleDelay,
            onLoadSubtitleFile = onLoadSubtitleFile,
            onDismiss = onCloseTracks,
        )
    }

    channelList?.let { list ->
        MobileChannelSheet(
            channelList = list,
            onSelectGroup = onSelectChannelGroup,
            onZap = onZapFromList,
            onDismiss = onCloseChannelList,
        )
    }

    errorState?.let { error ->
        AlertDialog(
            onDismissRequest = onExitOnError,
            title = { Text(stringResource(R.string.player_error_title)) },
            text = { Text(error.channelName + "\n" + error.message) },
            confirmButton = {
                Button(onClick = onRetryStream) { Text(stringResource(R.string.player_error_retry)) }
            },
            dismissButton = {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (error.canSkip) TextButton(onClick = onSkipError) { Text(stringResource(R.string.player_error_next)) }
                    TextButton(onClick = onExitOnError) { Text(stringResource(R.string.mobile_close)) }
                }
            },
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun MobileTracksSheet(
    snapshot: TracksSnapshot,
    subtitleDelayMs: Long,
    onSelectAudio: (Int, Int) -> Unit,
    onSelectSubtitle: (Int?, Int?) -> Unit,
    onChangeSubtitleDelay: (Long) -> Unit,
    onLoadSubtitleFile: () -> Unit = {},
    onDismiss: () -> Unit,
) {
    ModalBottomSheet(onDismissRequest = onDismiss) {
        LazyColumn(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            item { Text(stringResource(R.string.player_audio_title), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold) }
            if (snapshot.audioGroups.isEmpty()) {
                item { Text(stringResource(R.string.player_audio_empty), color = MaterialTheme.colorScheme.onSurfaceVariant) }
            }
            snapshot.audioGroups.forEachIndexed { groupIndex, group ->
                itemsIndexed(group.formats) { trackIndex, format ->
                    val label = format.language ?: format.label ?: stringResource(R.string.player_audio_title)
                    val details = listOfNotNull(
                        format.codecs,
                        format.channelCount.takeIf { it > 0 }?.let { stringResource(R.string.mobile_channels_n, it) },
                    ).joinToString(" · ")
                    ListItem(
                        headlineContent = { Text(label) },
                        supportingContent = { if (details.isNotBlank()) Text(details) },
                        trailingContent = { if (group.selectedIndex == trackIndex) Text(stringResource(R.string.mobile_selected)) },
                        modifier = Modifier.clickable { onSelectAudio(trackIndex, groupIndex) },
                    )
                }
            }
            item { Text(stringResource(R.string.player_subtitle_title), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold) }
            item {
                ListItem(
                    headlineContent = { Text(stringResource(R.string.player_subtitle_off)) },
                    trailingContent = { if (!snapshot.subtitlesEnabled) Text(stringResource(R.string.mobile_selected)) },
                    modifier = Modifier.clickable { onSelectSubtitle(null, null) },
                )
            }
            snapshot.subtitleGroups.forEachIndexed { groupIndex, group ->
                itemsIndexed(group.formats) { trackIndex, format ->
                    ListItem(
                        headlineContent = { Text(format.language ?: format.label ?: stringResource(R.string.player_subtitle_title)) },
                        supportingContent = { format.codecs?.let { Text(it) } },
                        trailingContent = { if (group.selectedIndex == trackIndex) Text(stringResource(R.string.mobile_selected)) },
                        modifier = Modifier.clickable { onSelectSubtitle(trackIndex, groupIndex) },
                    )
                }
            }
            item {
                Button(onClick = onLoadSubtitleFile) { Text(stringResource(R.string.player_load_subtitle)) }
            }
            item { Text(stringResource(R.string.player_subtitle_delay), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold) }
            item {
                Text(stringResource(R.string.mobile_seconds, (subtitleDelayMs / 1000.0).let { "%.1f".format(it) }))
                Slider(
                    value = subtitleDelayMs.toFloat(),
                    onValueChange = { onChangeSubtitleDelay(it.toLong()) },
                    valueRange = 0f..10_000f,
                )
            }
            item { Spacer(Modifier.height(20.dp)) }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun MobileChannelSheet(
    channelList: ChannelListUi,
    onSelectGroup: (Int) -> Unit,
    onZap: (ChannelGroup, com.drift.iptvplayer.data.Channel) -> Unit,
    onDismiss: () -> Unit,
) {
    val group = channelList.groups.getOrNull(channelList.groupIndex) ?: return
    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(Modifier.fillMaxWidth()) {
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                channelList.groups.forEachIndexed { index, item ->
                    FilterChip(
                        selected = index == channelList.groupIndex,
                        onClick = { onSelectGroup(index) },
                        label = { Text(item.title) },
                    )
                }
            }
            LazyColumn {
                itemsIndexed(group.channels, key = { _, channel -> channel.id }) { index, channel ->
                    val number = channelList.channelNumberOf(channel.id)
                    val now = channelList.nowByChannelId[channel.id]
                    ListItem(
                        headlineContent = { Text(channel.name) },
                        supportingContent = { now?.let { Text(it.title, maxLines = 1, overflow = TextOverflow.Ellipsis) } },
                        leadingContent = { Text(number?.let { "%03d".format(it) } ?: (index + 1).toString()) },
                        modifier = Modifier.clickable { onZap(group, channel) },
                    )
                }
            }
        }
    }
}

private fun AspectMode.toResizeMode(): Int = when (this) {
    AspectMode.FIT -> AspectRatioFrameLayout.RESIZE_MODE_FIT
    AspectMode.FILL -> AspectRatioFrameLayout.RESIZE_MODE_FILL
    AspectMode.ZOOM -> AspectRatioFrameLayout.RESIZE_MODE_ZOOM
}
