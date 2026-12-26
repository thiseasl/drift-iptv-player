package com.drift.iptvplayer.ui.wizard

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.runtime.getValue
import androidx.compose.runtime.collectAsState
import androidx.compose.ui.platform.LocalContext
import com.drift.iptvplayer.IptvApp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.tv.material3.Button
import androidx.tv.material3.MaterialTheme
import androidx.tv.material3.Text
import com.drift.iptvplayer.R
import com.drift.iptvplayer.ui.theme.IptvPalette
import coil.compose.AsyncImage

@Composable
fun WelcomeScreen(onConfigure: () -> Unit) {
    // A form sent from the phone lands in Instellingen: go there so it can be tested/saved.
    val phoneSubmission by com.drift.iptvplayer.data.settings.PhoneSetupServer.submission.collectAsState()
    androidx.compose.runtime.LaunchedEffect(phoneSubmission) {
        if (phoneSubmission != null) onConfigure()
    }
    Box(modifier = Modifier.fillMaxSize().background(IptvPalette.BackgroundDeep)) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 64.dp, vertical = 36.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            AsyncImage(
                model = R.drawable.drift_logo,
                contentDescription = stringResource(R.string.app_name),
                contentScale = ContentScale.Fit,
                modifier = Modifier.size(112.dp),
            )
            Spacer(Modifier.height(12.dp))
            Text(
                text = "DRIFT Player",
                style = MaterialTheme.typography.displaySmall.copy(
                    fontWeight = FontWeight.ExtraBold,
                    color = IptvPalette.TextPrimary,
                ),
            )
            Spacer(Modifier.height(16.dp))
            Text(
                text = "No playlist is associated with this Device ID",
                style = MaterialTheme.typography.headlineSmall.copy(
                    fontWeight = FontWeight.Bold,
                    color = IptvPalette.TextPrimary,
                ),
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "Add your playlist in DRIFT. Website upload does not sync into this app yet.",
                modifier = Modifier.widthIn(max = 720.dp),
                style = MaterialTheme.typography.bodyLarge.copy(color = IptvPalette.TextSecondary),
            )
            Spacer(Modifier.height(20.dp))
            WelcomeDeviceId()
            Spacer(Modifier.height(12.dp))
            com.drift.iptvplayer.ui.settings.PhoneSetupPanel(qrSize = 132.dp)
            Spacer(Modifier.height(20.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Button(onClick = onConfigure, modifier = Modifier.width(240.dp)) {
                    Text("Upload your playlist", style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold))
                }
                Button(onClick = onConfigure, modifier = Modifier.width(160.dp)) {
                    Text("Refresh")
                }
                Button(onClick = onConfigure, modifier = Modifier.width(180.dp)) {
                    Text("Language")
                }
            }
            Spacer(Modifier.height(24.dp))
            Text(
                text = "DRIFT is a media player only, and does not include any channels",
                style = MaterialTheme.typography.bodySmall.copy(color = IptvPalette.AccentSoft),
            )
        }
    }
}

@Composable
private fun WelcomeDeviceId() {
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
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(
            text = "Your MAC: $macAddress",
            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold, color = Color(0xFF59D5E6)),
        )
        Text(
            text = "Your Device ID: $deviceCode",
            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold, color = Color(0xFF59D5E6)),
        )
    }
}

@Composable
private fun WizardStep(number: String, title: String, body: String) {
    Column(
        modifier = Modifier
            .width(220.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(IptvPalette.SurfaceElevated)
            .padding(18.dp),
        verticalArrangement = Arrangement.Top,
    ) {
        Box(
            modifier = Modifier
                .size(36.dp)
                .clip(RoundedCornerShape(999.dp))
                .background(IptvPalette.Accent),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = number,
                style = MaterialTheme.typography.titleMedium.copy(
                    color = androidx.compose.ui.graphics.Color.White,
                    fontWeight = FontWeight.Black,
                ),
            )
        }
        Spacer(Modifier.height(12.dp))
        Text(
            text = title,
            style = MaterialTheme.typography.titleSmall.copy(
                color = IptvPalette.TextPrimary,
                fontWeight = FontWeight.Bold,
            ),
        )
        Spacer(Modifier.height(6.dp))
        Text(
            text = body,
            style = MaterialTheme.typography.bodySmall.copy(
                color = IptvPalette.TextSecondary,
            ),
        )
    }
}
