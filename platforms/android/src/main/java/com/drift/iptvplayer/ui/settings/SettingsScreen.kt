package com.drift.iptvplayer.ui.settings

import androidx.activity.compose.BackHandler
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color as AndroidColor
import android.net.Uri
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.OutlinedTextField
import androidx.compose.ui.window.Dialog
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import com.drift.iptvplayer.IptvApp
import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import androidx.tv.material3.Button
import androidx.tv.material3.ClickableSurfaceDefaults
import androidx.tv.material3.ExperimentalTvMaterial3Api
import androidx.tv.material3.MaterialTheme
import androidx.tv.material3.NonInteractiveSurfaceDefaults
import androidx.tv.material3.Surface
import androidx.tv.material3.Text
import com.drift.iptvplayer.R
import com.drift.iptvplayer.ui.parental.PinPad
import com.drift.iptvplayer.data.settings.SourceTestResult
import com.drift.iptvplayer.ui.theme.FocusStyle
import com.drift.iptvplayer.ui.theme.IptvPalette
import com.drift.iptvplayer.ui.theme.tvFocus
import coil.compose.AsyncImage

@Composable
fun SettingsScreen(
    onSaved: () -> Unit,
    onBack: () -> Unit,
    onOpenProfiles: () -> Unit,
    vm: SettingsViewModel = viewModel(),
) {
    val state by vm.state.collectAsState()
    var pinDialog by remember { mutableStateOf(false) }
    var languagePicker by remember { mutableStateOf<PreferredLanguageField?>(null) }
    var uiLanguageGrid by remember { mutableStateOf(false) }

    // BACK goes back without saving — matches the "Terug"-labelled button below, so the
    // remote BACK key is no longer a no-op on this screen.
    BackHandler(enabled = true, onBack = onBack)

    Box(modifier = Modifier.fillMaxSize().background(IptvPalette.BackgroundDeep)) {
        // Scrollable: on a 1080p TV (960×540 dp) the lower sections don't fit otherwise.
        Column(
            modifier = Modifier
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 64.dp, vertical = 36.dp),
            verticalArrangement = Arrangement.spacedBy(28.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth().height(64.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                AsyncImage(
                    model = R.drawable.drift_logo,
                    contentDescription = stringResource(R.string.app_name),
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.size(56.dp),
                )
                Spacer(Modifier.width(10.dp))
                Text(
                    stringResource(R.string.settings_screen_title),
                    style = MaterialTheme.typography.headlineSmall.copy(fontWeight = FontWeight.Bold),
                    color = IptvPalette.TextPrimary,
                )
                Spacer(Modifier.weight(1f))
                Button(onClick = onBack) { Text(stringResource(R.string.detail_back)) }
            }

            SettingsSection(title = stringResource(R.string.settings_premium_title)) {
                DriftPremiumSection()
            }

            SettingsSection(title = stringResource(R.string.settings_section_source)) {
                SourceSection(state = state, vm = vm, onSaved = onSaved, onBack = onBack)
            }

            SettingsSection(title = stringResource(R.string.settings_section_display)) {
                SwitchRow(
                    title = stringResource(R.string.settings_trailers_title),
                    body = stringResource(R.string.settings_trailers_body),
                    checked = state.trailersAutoplay,
                    onToggle = { vm.setTrailersAutoplay(!state.trailersAutoplay) },
                )
                SwitchRow(
                    title = stringResource(R.string.settings_av_sync_title),
                    body = stringResource(R.string.settings_av_sync_body),
                    checked = state.hardwareAvSync,
                    onToggle = { vm.setHardwareAvSync(!state.hardwareAvSync) },
                )
                SwitchRow(
                    title = stringResource(R.string.settings_afr_title),
                    body = stringResource(R.string.settings_afr_body),
                    checked = state.frameRateMatching,
                    onToggle = { vm.setFrameRateMatching(!state.frameRateMatching) },
                )
                ChoiceRow(
                    title = stringResource(R.string.settings_aspect_title),
                    value = aspectLabel(state.playerAspect),
                    onClick = vm::cycleAspect,
                )
                ChoiceRow(
                    title = stringResource(R.string.settings_audio_lang_title),
                    value = languageLabel(state.audioLanguage),
                    onClick = { languagePicker = PreferredLanguageField.Audio },
                )
                ChoiceRow(
                    title = stringResource(R.string.settings_subtitle_lang_title),
                    value = languageLabel(state.subtitleLanguage),
                    onClick = { languagePicker = PreferredLanguageField.Subtitle },
                )
            }

            SettingsSection(title = stringResource(R.string.settings_section_refresh)) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Button(onClick = { vm.refreshNow() }) {
                        Text(
                            if (state.refreshing) stringResource(R.string.status_refreshing)
                            else stringResource(R.string.settings_refresh_now),
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp),
                        )
                    }
                    if (state.refreshing) {
                        androidx.compose.material3.CircularProgressIndicator(
                            modifier = Modifier.size(16.dp),
                            strokeWidth = 2.dp,
                        )
                    }
                    if (state.refreshError != null && !state.refreshing) {
                        Text(
                            text = state.refreshError ?: "",
                            style = MaterialTheme.typography.bodySmall,
                            color = IptvPalette.Accent,
                        )
                    }
                }
                Text(
                    stringResource(R.string.settings_refresh_body),
                    style = MaterialTheme.typography.bodySmall,
                    color = IptvPalette.TextSecondary,
                )
                SwitchRow(
                    title = stringResource(R.string.settings_auto_refresh_title),
                    body = stringResource(R.string.settings_auto_refresh_body),
                    checked = state.autoRefreshEnabled,
                    onToggle = { vm.setAutoRefreshEnabled(!state.autoRefreshEnabled) },
                )
                if (state.autoRefreshEnabled) {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Button(onClick = { vm.bumpAutoRefreshHour(-1) }) {
                            Text(stringResource(R.string.settings_auto_refresh_hour_prev))
                        }
                        Text(
                            stringResource(R.string.settings_auto_refresh_hour, state.autoRefreshHour),
                            style = MaterialTheme.typography.titleMedium,
                            color = IptvPalette.TextPrimary,
                        )
                        Button(onClick = { vm.bumpAutoRefreshHour(1) }) {
                            Text(stringResource(R.string.settings_auto_refresh_hour_next))
                        }
                    }
                }
            }

            SettingsSection(title = stringResource(R.string.profiles_title)) {
                Text(
                    stringResource(R.string.profiles_body),
                    style = MaterialTheme.typography.bodyMedium,
                    color = IptvPalette.TextSecondary,
                )
                Button(onClick = onOpenProfiles) {
                    Text(
                        stringResource(R.string.profiles_manage),
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp),
                    )
                }
                ChoiceRow(
                    title = stringResource(R.string.settings_pin_title),
                    value = stringResource(if (state.parentalPinSet) R.string.settings_pin_set else R.string.settings_pin_unset),
                    onClick = { pinDialog = true },
                )
                Text(
                    stringResource(R.string.settings_pin_body),
                    style = MaterialTheme.typography.bodySmall,
                    color = IptvPalette.TextSecondary,
                )
                if (state.parentalPinSet) {
                    Button(onClick = { vm.setParentalPin("") }) {
                        Text(
                            stringResource(R.string.settings_pin_remove),
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp),
                        )
                    }
                }
            }

            // About + required attributions. The TMDB disclaimer wording is dictated by
            // their API terms of use.
            SettingsSection(title = stringResource(R.string.settings_help_title)) {
                val context = LocalContext.current
                Text(
                    stringResource(R.string.settings_help_body),
                    style = MaterialTheme.typography.bodyMedium,
                    color = IptvPalette.TextSecondary,
                )
                ChoiceRow(
                    title = stringResource(R.string.settings_ui_language),
                    value = state.uiLanguage,
                    onClick = { uiLanguageGrid = true },
                )
                Text(
                    stringResource(R.string.settings_backup_hint),
                    style = MaterialTheme.typography.bodySmall,
                    color = IptvPalette.TextSecondary,
                )
                var backupDraft by remember { mutableStateOf("") }
                Button(onClick = {
                    backupDraft = vm.exportSources()
                    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    clipboard.setPrimaryClip(ClipData.newPlainText("DRIFT source backup", backupDraft))
                }) {
                    Text(stringResource(R.string.settings_export_sources), modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp))
                }
                OutlinedTextField(
                    value = backupDraft,
                    onValueChange = { backupDraft = it },
                    label = { Text(stringResource(R.string.settings_import_sources)) },
                    modifier = Modifier.fillMaxWidth(),
                )
                Button(onClick = { vm.importSources(backupDraft) }) {
                    Text(stringResource(R.string.settings_import_sources), modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp))
                }
                state.backupMessage?.let {
                    Text(it, style = MaterialTheme.typography.bodySmall, color = IptvPalette.TextSecondary)
                }
            }

            SettingsSection(title = stringResource(R.string.about_title)) {
                listOf(
                    R.string.about_open_source,
                    R.string.about_tmdb_credit,
                    R.string.about_tmdb_disclaimer,
                ).forEach { res ->
                    Text(
                        stringResource(res),
                        style = MaterialTheme.typography.bodySmall,
                        color = IptvPalette.TextSecondary,
                    )
                }
            }
        }
        if (pinDialog) {
            PinPad(
                title = stringResource(R.string.pin_new),
                error = null,
                onComplete = { pin ->
                    vm.setParentalPin(pin)
                    pinDialog = false
                },
                onCancel = { pinDialog = false },
            )
        }
    }

    if (uiLanguageGrid) {
        val languageContext = LocalContext.current
        com.drift.iptvplayer.ui.common.DriftLanguageGrid(
            selected = state.uiLanguage,
            onSelect = { code ->
                vm.setUiLanguage(code)
                uiLanguageGrid = false
                (languageContext as? android.app.Activity)?.recreate()
            },
            onClose = { uiLanguageGrid = false },
        )
    }

    languagePicker?.let { field ->
        val selected = if (field == PreferredLanguageField.Audio) state.audioLanguage else state.subtitleLanguage
        LanguagePickerDialog(
            field = field,
            selectedCode = selected,
            onDismiss = { languagePicker = null },
            onSelect = { code ->
                if (field == PreferredLanguageField.Audio) vm.setAudioLanguage(code)
                else vm.setSubtitleLanguage(code)
                languagePicker = null
            },
        )
    }
}

private enum class PreferredLanguageField { Audio, Subtitle }

@Composable
private fun LanguagePickerDialog(
    field: PreferredLanguageField,
    selectedCode: String,
    onDismiss: () -> Unit,
    onSelect: (String) -> Unit,
) {
    var query by remember { mutableStateOf("") }
    val title = stringResource(
        if (field == PreferredLanguageField.Audio) R.string.settings_audio_lang_title
        else R.string.settings_subtitle_lang_title,
    )
    val languages = remember(query) {
        LanguageChoices
            .map { code -> code to java.util.Locale.forLanguageTag(code).getDisplayLanguage(java.util.Locale.ENGLISH) }
            .filter { (_, name) -> name.contains(query.trim(), ignoreCase = true) }
    }

    Dialog(onDismissRequest = onDismiss) {
        Surface(
            modifier = Modifier.width(640.dp),
            shape = RoundedCornerShape(18.dp),
            colors = NonInteractiveSurfaceDefaults.colors(containerColor = IptvPalette.SurfaceElevated),
        ) {
            Column(
                modifier = Modifier.padding(24.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    title,
                    style = MaterialTheme.typography.headlineSmall.copy(fontWeight = FontWeight.Bold),
                    color = IptvPalette.TextPrimary,
                )
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    label = { androidx.compose.material3.Text(stringResource(R.string.language_search)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                if (field == PreferredLanguageField.Audio) {
                    Button(onClick = { onSelect("") }, modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = if (selectedCode.isBlank()) "✓  ${stringResource(R.string.settings_lang_none)}"
                            else stringResource(R.string.settings_lang_none),
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
                        )
                    }
                } else {
                    Button(onClick = { onSelect("") }, modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = if (selectedCode.isBlank()) "✓  ${stringResource(R.string.settings_lang_none)}"
                            else stringResource(R.string.settings_lang_none),
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
                        )
                    }
                    Button(onClick = { onSelect("off") }, modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = if (selectedCode == "off") "✓  ${stringResource(R.string.settings_lang_off)}"
                            else stringResource(R.string.settings_lang_off),
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
                        )
                    }
                }
                LazyColumn(modifier = Modifier.heightIn(max = 360.dp)) {
                    items(languages, key = { it.first }) { (code, name) ->
                        Button(onClick = { onSelect(code) }, modifier = Modifier.fillMaxWidth()) {
                            Text(
                                text = if (selectedCode == code) "✓  $name" else name,
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
                            )
                        }
                    }
                }
                Button(onClick = onDismiss) {
                    Text(stringResource(R.string.detail_back))
                }
            }
        }
    }
}

@Composable
private fun SourceSection(
    state: SettingsUiState,
    vm: SettingsViewModel,
    onSaved: () -> Unit,
    onBack: () -> Unit,
) {
    if (state.savedPlaylists.isNotEmpty()) {
        Text(
            text = stringResource(R.string.settings_saved_playlists),
            style = MaterialTheme.typography.titleMedium,
            color = IptvPalette.TextPrimary,
        )
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            state.savedPlaylists.forEach { playlist ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        text = if (state.activePlaylistId == playlist.id) {
                            stringResource(R.string.settings_playlist_active, playlist.name)
                        } else playlist.name,
                        color = IptvPalette.TextPrimary,
                        modifier = Modifier.weight(1f),
                    )
                    if (state.activePlaylistId != playlist.id) {
                        Button(onClick = { vm.selectPlaylist(playlist) }) {
                            Text(stringResource(R.string.settings_playlist_select))
                        }
                    }
                    if (state.savedPlaylists.size > 1) {
                        Button(onClick = { vm.deletePlaylist(playlist) }) {
                            Text(stringResource(R.string.settings_playlist_remove))
                        }
                    }
                }
            }
        }
    }

    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        SegmentPill(
            label = stringResource(R.string.settings_source_m3u),
            selected = state.type == SourceType.M3u,
            onClick = { vm.setType(SourceType.M3u) },
        )
        SegmentPill(
            label = stringResource(R.string.settings_source_xtream),
            selected = state.type == SourceType.Xtream,
            onClick = { vm.setType(SourceType.Xtream) },
        )
    }
    if (state.filledFromPhone) {
        Text(
            stringResource(R.string.phone_setup_received),
            style = MaterialTheme.typography.bodyMedium,
            color = IptvPalette.AccentSoft,
        )
    }
    when (state.type) {
        SourceType.M3u -> OutlinedTextField(
            value = state.m3uUrl,
            onValueChange = vm::setM3uUrl,
            label = { androidx.compose.material3.Text(stringResource(R.string.settings_m3u_url)) },
            singleLine = true,
            modifier = Modifier.width(720.dp),
        )
        SourceType.Xtream -> Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedTextField(
                value = state.host,
                onValueChange = vm::setHost,
                label = { androidx.compose.material3.Text(stringResource(R.string.settings_xtream_host)) },
                singleLine = true,
                modifier = Modifier.width(720.dp),
            )
            OutlinedTextField(
                value = state.username,
                onValueChange = vm::setUsername,
                label = { androidx.compose.material3.Text(stringResource(R.string.settings_xtream_user)) },
                singleLine = true,
                modifier = Modifier.width(720.dp),
            )
            OutlinedTextField(
                value = state.password,
                onValueChange = vm::setPassword,
                label = { androidx.compose.material3.Text(stringResource(R.string.settings_xtream_pass)) },
                singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
                modifier = Modifier.width(720.dp),
            )
            OutlinedTextField(
                value = state.categoryFilter,
                onValueChange = vm::setCategoryFilter,
                label = { androidx.compose.material3.Text(stringResource(R.string.settings_category_filter)) },
                supportingText = {
                    androidx.compose.material3.Text(stringResource(R.string.settings_category_filter_hint))
                },
                singleLine = true,
                modifier = Modifier.width(720.dp),
            )
        }
    }
    OutlinedTextField(
        value = state.playlistExpirationDate,
        onValueChange = vm::setPlaylistExpirationDate,
        label = { androidx.compose.material3.Text(stringResource(R.string.settings_playlist_expiration)) },
        supportingText = { androidx.compose.material3.Text(stringResource(R.string.settings_playlist_expiration_hint)) },
        singleLine = true,
        modifier = Modifier.width(720.dp),
    )

    if (state.savedPlaylists.size < 8) {
        OutlinedTextField(
            value = state.playlistName,
            onValueChange = vm::setPlaylistName,
            label = { androidx.compose.material3.Text(stringResource(R.string.settings_playlist_name)) },
            singleLine = true,
            modifier = Modifier.width(720.dp),
        )
    }

    state.validationError?.let {
        Text(text = it, style = MaterialTheme.typography.bodyMedium, color = IptvPalette.Accent)
    }

    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        Button(onClick = { vm.save(onSaved) }) { Text(stringResource(R.string.settings_save)) }
        if (state.savedPlaylists.size < 8) {
            Button(onClick = vm::addPlaylist, enabled = !state.saving) {
                Text(stringResource(R.string.settings_playlist_add))
            }
        }
        Button(onClick = vm::testConnection) {
            Text(stringResource(if (state.testing) R.string.settings_testing else R.string.settings_test))
        }
        // Label matches BackHandler above — "Terug" is unambiguous about whether edits are
        // saved (they're not).
        Button(onClick = onBack) { Text(stringResource(R.string.detail_back)) }
        if (state.testing) {
            androidx.compose.material3.CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
        }
    }
    state.testResult?.let { TestResultLine(it) }

    Spacer(Modifier.height(4.dp))
    PhoneSetupPanel()
}

@Composable
private fun TestResultLine(result: SourceTestResult) {
    val (text, color) = when (result) {
        is SourceTestResult.Ok -> stringResource(
            R.string.settings_test_ok,
            formatCount(result.live),
            formatCount(result.movies),
            formatCount(result.series),
        ) to IptvPalette.TextPrimary
        is SourceTestResult.Failed -> {
            val reason = when (result.reason) {
                SourceTestResult.Reason.BadLogin -> stringResource(R.string.settings_test_bad_login)
                SourceTestResult.Reason.HostUnreachable -> stringResource(R.string.settings_test_unreachable)
                SourceTestResult.Reason.Timeout -> stringResource(R.string.settings_test_timeout)
                SourceTestResult.Reason.NotAPlaylist -> stringResource(R.string.settings_test_not_playlist)
                SourceTestResult.Reason.HttpError,
                SourceTestResult.Reason.Other,
                -> stringResource(R.string.settings_test_other, result.detail ?: "")
            }
            reason to IptvPalette.Accent
        }
    }
    Text(text = text, style = MaterialTheme.typography.bodyMedium, color = color)
}

private fun formatCount(n: Int): String =
    java.text.NumberFormat.getIntegerInstance(java.util.Locale.ENGLISH).format(n)

@Composable
private fun SettingsSection(title: String, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(
            text = title,
            style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
            color = IptvPalette.TextPrimary,
        )
        Box(
            modifier = Modifier
                .width(56.dp)
                .height(3.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(IptvPalette.Accent),
        )
        content()
    }
}

@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
internal fun SwitchRow(title: String, body: String?, checked: Boolean, onToggle: () -> Unit) {
    var focused by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(12.dp)
    Surface(
        onClick = onToggle,
        shape = ClickableSurfaceDefaults.shape(shape),
        colors = ClickableSurfaceDefaults.colors(
            containerColor = IptvPalette.SurfaceLift,
            contentColor = IptvPalette.TextPrimary,
            focusedContainerColor = FocusStyle.Fill,
            focusedContentColor = IptvPalette.TextPrimary,
        ),
        scale = ClickableSurfaceDefaults.scale(focusedScale = 1f),
        modifier = Modifier
            .width(720.dp)
            .onFocusChanged { focused = it.isFocused }
            .tvFocus(focused, shape),
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 18.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleSmall)
                body?.let {
                    Text(it, style = MaterialTheme.typography.bodySmall, color = IptvPalette.TextSecondary)
                }
            }
            Spacer(Modifier.width(16.dp))
            SwitchVisual(checked)
        }
    }
}

/** Track + thumb drawn in app colours; the whole row is the focus/click target. */
@Composable
private fun SwitchVisual(checked: Boolean) {
    Box(
        modifier = Modifier
            .size(width = 48.dp, height = 26.dp)
            .clip(RoundedCornerShape(999.dp))
            .background(if (checked) IptvPalette.Accent else IptvPalette.SurfaceElevated)
            .padding(3.dp),
        contentAlignment = if (checked) Alignment.CenterEnd else Alignment.CenterStart,
    ) {
        Box(
            modifier = Modifier
                .size(20.dp)
                .clip(RoundedCornerShape(999.dp))
                .background(Color.White),
        )
    }
}

@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
private fun ChoiceRow(title: String, value: String, onClick: () -> Unit) {
    var focused by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(12.dp)
    Surface(
        onClick = onClick,
        shape = ClickableSurfaceDefaults.shape(shape),
        colors = ClickableSurfaceDefaults.colors(
            containerColor = IptvPalette.SurfaceLift,
            contentColor = IptvPalette.TextPrimary,
            focusedContainerColor = FocusStyle.Fill,
            focusedContentColor = IptvPalette.TextPrimary,
        ),
        scale = ClickableSurfaceDefaults.scale(focusedScale = 1f),
        modifier = Modifier
            .width(720.dp)
            .onFocusChanged { focused = it.isFocused }
            .tvFocus(focused, shape),
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 18.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(title, style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
            Text(
                text = "$value  ›",
                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                color = IptvPalette.AccentSoft,
            )
        }
    }
}

@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
private fun SegmentPill(label: String, selected: Boolean, onClick: () -> Unit) {
    var focused by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(999.dp)
    Surface(
        onClick = onClick,
        shape = ClickableSurfaceDefaults.shape(shape),
        colors = ClickableSurfaceDefaults.colors(
            containerColor = if (selected) IptvPalette.Accent else IptvPalette.SurfaceLift,
            contentColor = if (selected) Color.White else IptvPalette.TextSecondary,
            focusedContainerColor = if (selected) IptvPalette.Accent else FocusStyle.Fill,
            focusedContentColor = Color.White,
        ),
        scale = ClickableSurfaceDefaults.scale(focusedScale = 1f),
        modifier = Modifier
            .onFocusChanged { focused = it.isFocused }
            .tvFocus(focused, shape, FocusStyle.ChipScale),
    ) {
        Text(
            label,
            style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
            modifier = Modifier.padding(horizontal = 22.dp, vertical = 10.dp),
        )
    }
}

@Composable
private fun aspectLabel(value: String): String = stringResource(
    when (value) {
        "FILL" -> R.string.player_aspect_fill
        "ZOOM" -> R.string.player_aspect_zoom
        else -> R.string.player_aspect_fit
    },
)

@Composable
private fun languageLabel(code: String): String = when (code) {
    "" -> stringResource(R.string.settings_lang_none)
    "off" -> stringResource(R.string.settings_lang_off)
    else -> java.util.Locale(code).getDisplayLanguage(java.util.Locale.ENGLISH)
        .replaceFirstChar { it.uppercase() }
}

@Composable
fun DriftPremiumSection() {
    val context = LocalContext.current
    val client = remember { IptvApp.get().driftLicensing }
    val scope = rememberCoroutineScope()
    var deviceCode by remember { mutableStateOf(context.getString(R.string.premium_registering)) }
    var macAddress by remember { mutableStateOf("…") }
    var status by remember { mutableStateOf(context.getString(R.string.premium_connecting)) }
    var activationUrl by remember { mutableStateOf<String?>(null) }
    var qrBitmap by remember { mutableStateOf<Bitmap?>(null) }
    var busy by remember { mutableStateOf(false) }

    fun renderQr(value: String): Bitmap {
        val matrix = QRCodeWriter().encode(value, BarcodeFormat.QR_CODE, 420, 420)
        return Bitmap.createBitmap(matrix.width, matrix.height, Bitmap.Config.ARGB_8888).apply {
            for (x in 0 until matrix.width) {
                for (y in 0 until matrix.height) {
                    setPixel(x, y, if (matrix[x, y]) AndroidColor.BLACK else AndroidColor.WHITE)
                }
            }
        }
    }

    LaunchedEffect(Unit) {
        macAddress = withContext(Dispatchers.IO) { IptvApp.get().driftMacIdentity.displayMac() }
        if (!client.isConfigured()) {
            deviceCode = context.getString(R.string.premium_not_configured)
            status = context.getString(R.string.premium_config_hint)
        } else {
            runCatching {
                withContext(Dispatchers.IO) { client.registerDevice() }
            }.onSuccess { device ->
                deviceCode = device.activationCode
                macAddress = withContext(Dispatchers.IO) { IptvApp.get().driftMacIdentity.displayMac() }
                status = runCatching {
                    withContext(Dispatchers.IO) { client.entitlementSummary() }
                }.getOrElse { it.message ?: context.getString(R.string.premium_status_unavailable) }
            }.onFailure {
                deviceCode = context.getString(R.string.premium_registration_unavailable)
                status = it.message ?: context.getString(R.string.premium_registration_failed)
            }
        }
    }

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(
            stringResource(R.string.premium_trial_body),
            style = MaterialTheme.typography.bodySmall,
            color = IptvPalette.TextSecondary,
        )
        Text(
            stringResource(R.string.premium_mac, macAddress),
            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
            color = IptvPalette.AccentSoft,
        )
        Text(
            stringResource(R.string.premium_device_id, deviceCode),
            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
            color = IptvPalette.AccentSoft,
        )
        Text(
            stringResource(R.string.premium_generated_id),
            style = MaterialTheme.typography.bodySmall,
            color = IptvPalette.TextSecondary,
        )
        Text(
            stringResource(R.string.premium_bound),
            style = MaterialTheme.typography.bodySmall,
            color = IptvPalette.TextSecondary,
        )
        Text(status, style = MaterialTheme.typography.bodySmall, color = IptvPalette.TextPrimary)

        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Button(
                onClick = {
                    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    clipboard.setPrimaryClip(ClipData.newPlainText("DRIFT Device ID", deviceCode))
                    status = context.getString(R.string.premium_copied)
                },
                enabled = deviceCode.startsWith("DRFT-"),
            ) { Text(stringResource(R.string.premium_copy_id)) }
            Button(
                onClick = {
                    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    clipboard.setPrimaryClip(ClipData.newPlainText("DRIFT MAC", macAddress))
                    status = context.getString(R.string.premium_mac_copied)
                },
                enabled = macAddress.contains(":"),
            ) { Text(stringResource(R.string.premium_copy_mac)) }
            Button(
                onClick = {
                    if (busy) return@Button
                    busy = true
                    scope.launch {
                        try {
                            val pairing = withContext(Dispatchers.IO) { client.createPairingLink() }
                            activationUrl = pairing.activationUrl
                            qrBitmap = withContext(Dispatchers.Default) { renderQr(pairing.activationUrl) }
                            status = context.getString(R.string.premium_scan_qr)
                        } catch (error: Exception) {
                            status = error.message ?: context.getString(R.string.premium_qr_failed)
                        } finally {
                            busy = false
                        }
                    }
                },
                enabled = !busy && deviceCode.startsWith("DRFT-"),
            ) { Text(stringResource(if (busy) R.string.premium_creating else R.string.premium_show_qr)) }
            Button(
                onClick = {
                    scope.launch {
                        status = runCatching {
                            withContext(Dispatchers.IO) { client.entitlementSummary() }
                        }.getOrElse { it.message ?: context.getString(R.string.premium_refresh_failed) }
                    }
                },
                enabled = deviceCode.startsWith("DRFT-") && !busy,
            ) { Text(stringResource(R.string.premium_refresh)) }
        }

        qrBitmap?.let { bitmap ->
            Image(
                bitmap = bitmap.asImageBitmap(),
                contentDescription = stringResource(R.string.premium_qr_cd),
                modifier = Modifier.size(220.dp),
            )
        }
        activationUrl?.let { url ->
            Button(onClick = {
                runCatching {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                }.onFailure { status = context.getString(R.string.premium_open_link, url) }
            }) { Text(stringResource(R.string.premium_open_website)) }
            Text(
                url,
                style = MaterialTheme.typography.bodySmall,
                color = IptvPalette.TextSecondary,
            )
        }
    }
}
