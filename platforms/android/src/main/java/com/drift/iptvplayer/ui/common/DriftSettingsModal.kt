package com.drift.iptvplayer.ui.common

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.R
import com.drift.iptvplayer.ui.parental.PinPad
import com.drift.iptvplayer.ui.settings.PhoneSetupPanel
import com.drift.iptvplayer.ui.theme.IptvPalette
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.TimeZone

@Composable
fun DriftSettingsModal(
    onClose: () -> Unit,
    onLanguage: () -> Unit,
    onChangePlaylist: () -> Unit,
    onPremium: () -> Unit,
    onProfiles: () -> Unit = {},
) {
    val context = LocalContext.current
    val app = IptvApp.get()
    val scope = rememberCoroutineScope()
    val autoRefresh by app.settings.autoRefreshEnabled.collectAsState(initial = false)
    val uiLanguage by app.settings.uiLanguage.collectAsState(initial = "en")
    val pinSet by app.settings.parentalPinSet.collectAsState(initial = false)
    val kidsMode by app.kidsMode.collectAsState()
    var macAddress by remember { mutableStateOf("…") }
    var deviceCode by remember { mutableStateOf(context.getString(R.string.premium_registering)) }
    var pinDialog by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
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

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xCC080B18)),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier
                .width(640.dp)
                .heightIn(max = 560.dp)
                .background(IptvPalette.SurfaceElevated, RoundedCornerShape(18.dp))
                .padding(22.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text("Settings", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 22.sp)
            Text("DRIFT Player", color = IptvPalette.AccentSoft, fontWeight = FontWeight.SemiBold)
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text("Auto refresh playlist", color = Color.White)
                Switch(
                    checked = autoRefresh,
                    onCheckedChange = { enabled ->
                        scope.launch { app.settings.setAutoRefreshEnabled(enabled) }
                    },
                )
            }
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Time zone", color = Color.White)
                Text(TimeZone.getDefault().id, color = IptvPalette.TextSecondary)
            }
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Your MAC", color = Color.White)
                Text(macAddress, color = IptvPalette.AccentSoft, fontWeight = FontWeight.Bold)
            }
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Device ID", color = Color.White)
                Text(deviceCode, color = IptvPalette.AccentSoft, fontWeight = FontWeight.Bold)
            }
            Text(
                "Kids Mode uses a PIN stored on this device. Hardware MAC lock is not used.",
                color = IptvPalette.TextSecondary,
                fontSize = 12.sp,
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                Button(onClick = onLanguage, modifier = Modifier.weight(1f).heightIn(min = 48.dp)) {
                    Text("Language (${uiLanguage.uppercase()})")
                }
                Button(onClick = onProfiles, modifier = Modifier.weight(1f).heightIn(min = 48.dp)) {
                    Text("Profiles")
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                Button(onClick = { pinDialog = true }, modifier = Modifier.weight(1f).heightIn(min = 48.dp)) {
                    Text(if (pinSet) "Change your PIN" else "Set Kids PIN")
                }
                Button(onClick = onPremium, modifier = Modifier.weight(1f).heightIn(min = 48.dp)) {
                    Text("Premium / activation")
                }
            }
            Text(
                if (kidsMode) "Kids Mode is on for the active profile." else "Kids Mode is off.",
                color = IptvPalette.TextSecondary,
                fontSize = 12.sp,
            )
            PhoneSetupPanel(qrSize = 110.dp)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                Button(onClick = onChangePlaylist, modifier = Modifier.weight(1f).heightIn(min = 48.dp)) {
                    Text("Change Playlist")
                }
                Button(onClick = onClose, modifier = Modifier.weight(1f).heightIn(min = 48.dp)) {
                    Text("Close")
                }
            }
            DriftDeviceIdFooter()
        }
        if (pinDialog) {
            PinPad(
                title = "Set Kids PIN",
                error = null,
                onComplete = { pin ->
                    scope.launch { app.settings.setParentalPin(pin) }
                    pinDialog = false
                },
                onCancel = { pinDialog = false },
            )
        }
        Spacer(Modifier.width(0.dp))
    }
}
