package com.drift.iptvplayer.data.settings

import java.security.MessageDigest
import java.util.Locale

/**
 * MAC-format helpers for on-screen display.
 *
 * A hardware MAC is accepted only when the OS returns a universally administered
 * unicast address that is not the Android blocked placeholder 02:00:00:00:00:00.
 *
 * When the OS hides the hardware MAC, [appMacFromDeviceId] builds a stable
 * app-generated display identifier in MAC format from the existing Device ID.
 * That value is not a hardware MAC.
 */
object DriftMacFormat {
    const val BLOCKED_PLACEHOLDER = "02:00:00:00:00:00"
    private val MAC_PATTERN = Regex("^[0-9a-f]{2}(:[0-9a-f]{2}){5}$")

    fun normalize(raw: String?): String? {
        val compact = raw
            ?.trim()
            ?.lowercase(Locale.US)
            ?.replace('-', ':')
            ?.replace('.', ':')
            ?: return null
        val withColons = if (':' in compact) {
            compact
        } else if (compact.length == 12 && compact.all { it in '0'..'9' || it in 'a'..'f' }) {
            compact.chunked(2).joinToString(":")
        } else {
            compact
        }
        return withColons.takeIf { MAC_PATTERN.matches(it) }
    }

    fun isBlockedPlaceholder(mac: String): Boolean =
        normalize(mac) == BLOCKED_PLACEHOLDER

    /**
     * True only for a real hardware MAC the OS actually exposed.
     * Locally administered, multicast, empty, and placeholder values are rejected.
     */
    fun isHardwareMac(raw: String?): Boolean {
        val mac = normalize(raw) ?: return false
        if (mac == BLOCKED_PLACEHOLDER) return false
        if (mac == "00:00:00:00:00:00") return false
        val first = mac.substring(0, 2).toInt(16)
        val multicast = first and 0x01 != 0
        val locallyAdministered = first and 0x02 != 0
        return !multicast && !locallyAdministered
    }

    /**
     * Stable app-generated display identifier in MAC format, derived from [deviceId].
     * The locally administered bit is set so this value is never treated as a hardware MAC.
     */
    fun appMacFromDeviceId(deviceId: String): String {
        val digest = MessageDigest.getInstance("SHA-256")
            .digest("DRIFT-APP-MAC:$deviceId".toByteArray(Charsets.UTF_8))
        val bytes = digest.copyOf(6)
        bytes[0] = ((bytes[0].toInt() or 0x02) and 0xFE).toByte()
        val formatted = bytes.joinToString(":") { byte ->
            "%02x".format(Locale.US, byte.toInt() and 0xFF)
        }
        return if (formatted == BLOCKED_PLACEHOLDER) "02:00:00:00:00:01" else formatted
    }
}
