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
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.style.TextOverflow
import androidx.lifecycle.viewmodel.compose.viewModel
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
import com.drift.iptvplayer.R
import com.drift.iptvplayer.data.Channel
import com.drift.iptvplayer.data.ContentType
import com.drift.iptvplayer.ui.channels.CategoryItem
import com.drift.iptvplayer.ui.channels.LogoCard
import com.drift.iptvplayer.ui.channels.PosterCard
import com.drift.iptvplayer.ui.theme.IptvPalette
import com.drift.iptvplayer.ui.theme.FocusStyle
import com.drift.iptvplayer.ui.theme.tvFocus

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
    vm: CategoriesViewModel = viewModel(key = "categories-${type.name}-$radiosOnly"),
) {
    LaunchedEffect(type, initialCategory, radiosOnly) { vm.load(type, initialCategory, radiosOnly) }
    val state by vm.state.collectAsState()
    BackHandler(enabled = true, onBack = onBack)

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

    Row(
        modifier = Modifier
            .fillMaxSize()
            .background(IptvPalette.BackgroundDeep),
    ) {
        Column(
            modifier = Modifier
                .width(72.dp)
                .fillMaxHeight()
                .background(Color(0xFF050814))
                .padding(vertical = 16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            RailButton("▣", type == ContentType.MOVIE) { onOpenType(ContentType.MOVIE, false) }
            RailButton("▤", type == ContentType.SERIES) { onOpenType(ContentType.SERIES, false) }
            RailButton("▶", type == ContentType.TV && !radiosOnly) { onOpenType(ContentType.TV, false) }
            RailButton("◉", radiosOnly) { onOpenType(ContentType.TV, true) }
            RailButton("☰", false, onOpenGuide)
            RailButton("⚙", false, onOpenSettings)
            RailButton("⌂", false, onBack)
            Spacer(Modifier.weight(1f))
            RailButton("⏻", false, onBack)
        }
    Column(
        modifier = Modifier
            .weight(1f)
            .fillMaxHeight()
            .padding(horizontal = 24.dp, vertical = 24.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().height(56.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            AsyncImage(
                model = R.drawable.drift_logo,
                contentDescription = stringResource(R.string.app_name),
                contentScale = androidx.compose.ui.layout.ContentScale.Fit,
                modifier = Modifier.size(56.dp),
            )
            Spacer(Modifier.width(12.dp))
            Column {
                Text(
                    text = stringResource(R.string.categories_title, stringResource(titleRes)),
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                    color = IptvPalette.TextPrimary,
                )
            }
            androidx.compose.foundation.layout.Spacer(Modifier.weight(1f))
            Button(onClick = onBack) { Text(stringResource(R.string.detail_back)) }
        }
        Spacer(Modifier.height(12.dp))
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
                    val isSelected = cat == state.selected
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
                            onClick = { if (channel.streamUrl != null) onOpen(channel, playable) },
                            modifier = Modifier.fillMaxWidth()
                                .onFocusChanged { focusState ->
                                    focused = focusState.isFocused
                                    if (focused) focusedChannel = channel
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
                val preview = focusedChannel
                Column(
                    modifier = Modifier.weight(1f).fillMaxHeight(),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Box(
                        modifier = Modifier.weight(1f).fillMaxWidth()
                            .background(IptvPalette.BackgroundDeep, RoundedCornerShape(14.dp)),
                        contentAlignment = Alignment.Center,
                    ) {
                        if (!preview?.logoUrl.isNullOrBlank()) {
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
                                modifier = Modifier.size(190.dp),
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
                    Text(
                        text = preview?.groupTitle?.takeIf { it.isNotBlank() } ?: "Live TV",
                        style = MaterialTheme.typography.bodyMedium,
                        color = IptvPalette.TextSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Surface(
                        onClick = { preview?.let { if (it.streamUrl != null) onOpen(it, playable) } },
                        enabled = preview?.streamUrl != null,
                        modifier = Modifier.fillMaxWidth().height(52.dp),
                        shape = ClickableSurfaceDefaults.shape(RoundedCornerShape(10.dp)),
                        colors = ClickableSurfaceDefaults.colors(
                            containerColor = IptvPalette.Accent,
                            contentColor = Color.White,
                            focusedContainerColor = IptvPalette.Accent.copy(alpha = 0.84f),
                            focusedContentColor = Color.White,
                            disabledContainerColor = IptvPalette.SurfaceElevated,
                            disabledContentColor = IptvPalette.TextSecondary,
                        ),
                        scale = ClickableSurfaceDefaults.scale(focusedScale = 1f),
                    ) {
                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            Text("▶   PLAY CHANNEL", style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.Bold))
                        }
                    }
                }
            } else if (!state.loading && state.items.isEmpty()) {
                Box(Modifier.weight(1f).fillMaxHeight(), contentAlignment = Alignment.Center) {
                    Text(
                        text = stringResource(R.string.categories_empty),
                        style = MaterialTheme.typography.titleMedium,
                        color = IptvPalette.TextSecondary,
                    )
                }
            } else androidx.compose.runtime.key(state.selected) {
                TvLazyVerticalGrid(
                    columns = if (type == ContentType.TV) TvGridCells.Adaptive(220.dp) else TvGridCells.Adaptive(168.dp),
                    modifier = Modifier.weight(1f).fillMaxHeight(),
                    contentPadding = PaddingValues(top = 12.dp, bottom = 48.dp, start = 12.dp, end = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(16.dp),
                    verticalArrangement = Arrangement.spacedBy(20.dp),
                ) {
                    items(state.items, key = { it.id }) { channel ->
                        when (type) {
                            ContentType.TV -> LogoCard(
                                channel = channel,
                                progressFraction = null,
                                onClick = { if (channel.streamUrl != null) onOpen(channel, playable) },
                            )
                            ContentType.MOVIE, ContentType.SERIES -> PosterCard(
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
    }
}

@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
private fun RailButton(label: String, selected: Boolean, onClick: () -> Unit) {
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
            Text(label, fontWeight = FontWeight.Bold)
        }
    }
}
