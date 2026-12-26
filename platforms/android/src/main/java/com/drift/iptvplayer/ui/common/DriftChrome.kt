package com.drift.iptvplayer.ui.common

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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.R
import com.drift.iptvplayer.data.repo.ImportProgress
import com.drift.iptvplayer.ui.theme.IptvPalette
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

val DriftUiLanguages = listOf(
    "en" to "English",
    "el" to "Ελληνικά",
    "es" to "Español",
    "fr" to "Français",
    "de" to "Deutsch",
)

fun importProgressLabel(progress: ImportProgress?): String {
    if (progress == null) return "Loading catalogue"
    val count = java.text.NumberFormat.getIntegerInstance(Locale.ENGLISH).format(progress.count)
    return when (progress.stage) {
        ImportProgress.Stage.Downloading -> {
            val fraction = progress.fraction
            if (fraction != null) {
                "Downloading playlist · ${(fraction * 100).toInt()}%"
            } else if (progress.bytesRead > 0) {
                "Downloading playlist · ${progress.bytesRead / 1024} KB"
            } else {
                "Downloading playlist"
            }
        }
        ImportProgress.Stage.Live -> "Reading live channels · $count"
        ImportProgress.Stage.Movies -> "Reading movies · $count"
        ImportProgress.Stage.Series -> "Reading series · $count"
        ImportProgress.Stage.Saving -> "Organising catalogue · $count"
    }
}

fun formatEpgClock(ms: Long): String =
    SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(ms))

@Composable
fun DriftDeviceIdFooter(modifier: Modifier = Modifier) {
    val context = LocalContext.current
    var deviceCode by remember { mutableStateOf(context.getString(R.string.premium_registering)) }
    var macAddress by remember { mutableStateOf("…") }
    LaunchedEffect(Unit) {
        val app = IptvApp.get()
        macAddress = withContext(Dispatchers.IO) { app.driftMacIdentity.displayMac() }
        val client = app.driftLicensing
        deviceCode = if (!client.isConfigured()) {
            context.getString(R.string.premium_not_configured)
        } else {
            runCatching { withContext(Dispatchers.IO) { client.registerDevice().activationCode } }
                .getOrElse { context.getString(R.string.premium_registration_unavailable) }
        }
        macAddress = withContext(Dispatchers.IO) { app.driftMacIdentity.displayMac() }
    }
    Column(modifier = modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(
            text = "Your MAC: $macAddress",
            color = IptvPalette.TextSecondary,
            fontSize = 12.sp,
        )
        Text(
            text = "Device ID $deviceCode",
            color = IptvPalette.TextSecondary,
            fontSize = 12.sp,
        )
    }
}

@Composable
fun DriftLoadingOverlay(
    progress: ImportProgress?,
    onCancel: (() -> Unit)? = null,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xE6080B18)),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier
                .width(420.dp)
                .background(IptvPalette.SurfaceElevated, RoundedCornerShape(18.dp))
                .padding(28.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            CircularProgressIndicator(color = IptvPalette.AccentSoft, modifier = Modifier.size(42.dp))
            Text(
                text = importProgressLabel(progress),
                color = Color.White,
                fontWeight = FontWeight.Bold,
            )
            val fraction = progress?.fraction
            if (fraction != null) {
                LinearProgressIndicator(
                    progress = { fraction },
                    modifier = Modifier.fillMaxWidth().height(8.dp),
                    color = IptvPalette.Accent,
                    trackColor = IptvPalette.BackgroundDeep,
                )
            } else {
                LinearProgressIndicator(
                    modifier = Modifier.fillMaxWidth().height(8.dp),
                    color = IptvPalette.Accent,
                    trackColor = IptvPalette.BackgroundDeep,
                )
            }
            progress?.takeIf { it.count > 0 }?.let {
                Text("${it.count} items", color = IptvPalette.TextSecondary, fontSize = 13.sp)
            }
            Text(
                text = "Back cancels this screen. The saved list stays available.",
                color = IptvPalette.TextSecondary,
                fontSize = 12.sp,
            )
            onCancel?.let { cancel ->
                Button(onClick = cancel, modifier = Modifier.heightIn(min = 48.dp)) {
                    Text("Back / Menu")
                }
            }
            DriftDeviceIdFooter()
        }
    }
}

@Composable
fun DriftLanguageGrid(
    selected: String,
    onSelect: (String) -> Unit,
    onClose: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xCC080B18)),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier
                .width(520.dp)
                .background(IptvPalette.SurfaceElevated, RoundedCornerShape(18.dp))
                .padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text("Change the language", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 20.sp)
            DriftUiLanguages.chunked(2).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    row.forEach { (code, label) ->
                        Button(
                            onClick = { onSelect(code) },
                            modifier = Modifier.weight(1f).heightIn(min = 48.dp),
                        ) {
                            Text(if (code == selected) "✓ $label" else label)
                        }
                    }
                    if (row.size == 1) Spacer(Modifier.weight(1f))
                }
            }
            Button(onClick = onClose, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
                Text(stringResource(R.string.mobile_close))
            }
        }
    }
}

@Composable
fun DriftExitConfirm(
    onStay: () -> Unit,
    onExit: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xCC080B18)),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier
                .background(IptvPalette.SurfaceElevated, RoundedCornerShape(18.dp))
                .padding(28.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text("Do you want to exit the application?", color = Color.White, fontWeight = FontWeight.Bold)
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Button(onClick = onStay, modifier = Modifier.heightIn(min = 48.dp).width(140.dp)) {
                    Text("Stay")
                }
                Button(onClick = onExit, modifier = Modifier.heightIn(min = 48.dp).width(220.dp)) {
                    Text("Exit the application")
                }
            }
            DriftDeviceIdFooter()
        }
    }
}
