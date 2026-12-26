package com.drift.iptvplayer.ui.common

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Dashboard
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Fullscreen
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.PowerSettingsNew
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.drift.iptvplayer.R
import com.drift.iptvplayer.ui.theme.IptvPalette
import kotlinx.coroutines.delay
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class DriftSidebarActions(
    val onDashboard: () -> Unit,
    val onFavourites: () -> Unit,
    val onFullScreen: () -> Unit,
    val onLock: () -> Unit,
    val onSearch: () -> Unit,
    val onVoiceSearch: () -> Unit,
    val onReload: () -> Unit,
    val onSettings: () -> Unit,
    val onInformation: () -> Unit,
    val onExit: () -> Unit,
    val favouritesSelected: Boolean = false,
    val searchSelected: Boolean = false,
    val locked: Boolean = false,
)

@Composable
fun DriftIconSidebar(
    actions: DriftSidebarActions,
    modifier: Modifier = Modifier,
) {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    var tooltip by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            delay(15_000L)
        }
    }
    val clock = remember(now) {
        SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(now))
    }
    Box(modifier = modifier.fillMaxHeight()) {
        Column(
            modifier = Modifier
                .width(72.dp)
                .fillMaxHeight()
                .background(Color(0xFF050814))
                .padding(vertical = 10.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            AsyncImage(
                model = R.drawable.drift_logo,
                contentDescription = stringResource(R.string.app_name),
                contentScale = ContentScale.Fit,
                modifier = Modifier.size(40.dp),
            )
            Text(clock, color = IptvPalette.TextSecondary, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
            SidebarIcon(Icons.Filled.Dashboard, "Dashboard", false) {
                tooltip = "Dashboard"
                actions.onDashboard()
            }
            SidebarIcon(Icons.Filled.Favorite, "Favourites list", actions.favouritesSelected) {
                tooltip = "Favourites list"
                actions.onFavourites()
            }
            SidebarIcon(Icons.Filled.Fullscreen, "Full screen", false) {
                tooltip = "Full screen"
                actions.onFullScreen()
            }
            SidebarIcon(Icons.Filled.Lock, if (actions.locked) "Unlock" else "Lock", actions.locked) {
                tooltip = if (actions.locked) "Unlock" else "Lock"
                actions.onLock()
            }
            SidebarIcon(Icons.Filled.Search, "Search", actions.searchSelected) {
                tooltip = "Search"
                actions.onSearch()
            }
            SidebarIcon(Icons.Filled.Mic, "Voice search", false) {
                tooltip = "Voice search"
                actions.onVoiceSearch()
            }
            SidebarIcon(Icons.Filled.Refresh, "Reload", false) {
                tooltip = "Reload"
                actions.onReload()
            }
            SidebarIcon(Icons.Filled.Settings, "Settings", false) {
                tooltip = "Settings"
                actions.onSettings()
            }
            SidebarIcon(Icons.Filled.Info, "Information", false) {
                tooltip = "Information"
                actions.onInformation()
            }
            Spacer(Modifier.weight(1f))
            SidebarIcon(Icons.Filled.PowerSettingsNew, "Exit the application", false) {
                tooltip = "Exit the application"
                actions.onExit()
            }
        }
        tooltip?.let { label ->
            Text(
                text = label,
                color = Color.White,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier
                    .align(Alignment.CenterStart)
                    .padding(start = 78.dp)
                    .background(Color(0xEE1A1F2E), RoundedCornerShape(999.dp))
                    .padding(horizontal = 12.dp, vertical = 6.dp),
            )
            LaunchedEffect(label) {
                delay(1_400L)
                if (tooltip == label) tooltip = null
            }
        }
    }
}

@Composable
private fun SidebarIcon(
    icon: ImageVector,
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
) {
    Box(
        modifier = Modifier
            .size(44.dp)
            .border(
                1.dp,
                if (selected) IptvPalette.AccentSoft else Color.White.copy(alpha = 0.18f),
                RoundedCornerShape(999.dp),
            )
            .background(
                if (selected) IptvPalette.AccentSoft.copy(alpha = 0.25f) else Color.White.copy(alpha = 0.08f),
                RoundedCornerShape(999.dp),
            )
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, contentDescription = label, tint = Color.White, modifier = Modifier.size(22.dp))
    }
}

@Composable
fun DriftPlayerRail(
    isLive: Boolean,
    favorite: Boolean,
    onReturn: () -> Unit,
    onChannels: () -> Unit,
    onFavourite: () -> Unit,
    onVideoSize: () -> Unit,
    onReplay: () -> Unit,
    onSubtitles: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .background(Color(0xCC080B18), RoundedCornerShape(16.dp))
            .padding(8.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        PlayerRailButton("Return", onReturn)
        if (isLive) PlayerRailButton("Channels", onChannels)
        PlayerRailButton(if (favorite) "★ Saved" else "Favourites", onFavourite)
        PlayerRailButton("Video size", onVideoSize)
        if (!isLive) PlayerRailButton("Subtitles", onSubtitles)
        PlayerRailButton("Replay", onReplay)
    }
}

@Composable
private fun PlayerRailButton(label: String, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .width(118.dp)
            .height(44.dp)
            .background(Color.White.copy(alpha = 0.10f), RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center,
    ) {
        Text(label, color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
    }
}
