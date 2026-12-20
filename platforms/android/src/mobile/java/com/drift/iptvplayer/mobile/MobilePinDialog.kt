package com.drift.iptvplayer.mobile

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import com.drift.iptvplayer.R
import com.drift.iptvplayer.ui.parental.PIN_LEGACY_MIN_LENGTH
import com.drift.iptvplayer.ui.parental.PIN_MAX_LENGTH
import com.drift.iptvplayer.ui.parental.isValidExistingParentalPin
import com.drift.iptvplayer.ui.parental.isValidNewParentalPin

@Composable
fun MobilePinDialog(
    title: String,
    confirmLabel: String,
    requireConfirmation: Boolean,
    error: String?,
    onSubmit: (String) -> Unit,
    onCancel: () -> Unit,
) {
    var pin by remember { mutableStateOf("") }
    var confirmation by remember { mutableStateOf("") }
    val valid = if (requireConfirmation) {
        isValidNewParentalPin(pin) && pin == confirmation
    } else {
        isValidExistingParentalPin(pin)
    }
    AlertDialog(
        onDismissRequest = onCancel,
        title = { Text(title) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                OutlinedTextField(
                    value = pin,
                    onValueChange = { pin = it.filter(Char::isDigit).take(PIN_MAX_LENGTH) },
                    label = { Text(stringResource(if (requireConfirmation) R.string.mobile_new_pin else R.string.mobile_pin_label)) },
                    singleLine = true,
                    visualTransformation = PasswordVisualTransformation(),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                )
                if (requireConfirmation) {
                    OutlinedTextField(
                        value = confirmation,
                        onValueChange = { confirmation = it.filter(Char::isDigit).take(PIN_MAX_LENGTH) },
                        label = { Text(stringResource(R.string.mobile_confirm_pin)) },
                        singleLine = true,
                        visualTransformation = PasswordVisualTransformation(),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                    )
                    Text(stringResource(R.string.mobile_pin_new_digits, PIN_MAX_LENGTH))
                } else {
                    Text(stringResource(R.string.mobile_pin_existing_digits, PIN_LEGACY_MIN_LENGTH, PIN_MAX_LENGTH))
                }
                error?.let { Text(it) }
            }
        },
        confirmButton = {
            Button(onClick = { onSubmit(pin) }, enabled = valid) { Text(confirmLabel) }
        },
        dismissButton = {
            Button(onClick = onCancel) { Text(stringResource(R.string.mobile_cancel)) }
        },
    )
}
