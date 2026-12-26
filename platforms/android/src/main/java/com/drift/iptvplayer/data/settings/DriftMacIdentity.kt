package com.drift.iptvplayer.data.settings

import android.content.Context
import android.net.wifi.WifiManager
import java.net.NetworkInterface
import java.util.Locale

/**
 * Resolves the MAC string shown in the Android UI.
 *
 * Display order:
 * 1. A real hardware MAC if the OS exposes one that is not 02:00:00:00:00:00.
 * 2. Otherwise a stable app-generated display identifier in MAC format, derived once
 *    from the existing Device ID / installation identity and stored securely.
 *
 * The fallback value is not a hardware MAC. Licensing continues to use Device ID.
 */
class DriftMacIdentity(
    context: Context,
    private val licensing: DriftLicensingClient,
) {
    private val appContext = context.applicationContext
    private val preferences = appContext.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
    private val secrets = SecretStorage()

    fun displayMac(): String {
        readHardwareMac()?.let { return it }
        persistedAppMac()?.let { return it }
        if (licensing.isConfigured()) {
            runCatching { licensing.registerDevice() }
        }
        val generated = DriftMacFormat.appMacFromDeviceId(licensing.localDeviceSeed())
        persistAppMac(generated)
        return generated
    }

    fun readHardwareMac(): String? {
        preferredInterfaceMac()?.let { return it }
        wifiMac()?.let { return it }
        return null
    }

    private fun preferredInterfaceMac(): String? {
        val interfaces = runCatching {
            NetworkInterface.getNetworkInterfaces()?.toList().orEmpty()
        }.getOrDefault(emptyList())
        val ranked = interfaces
            .filter { nif ->
                runCatching { !nif.isLoopback && nif.hardwareAddress?.size == 6 }.getOrDefault(false)
            }
            .sortedBy { nif ->
                val name = nif.name.lowercase(Locale.US)
                when {
                    name.startsWith("eth") -> 0
                    name.startsWith("en") -> 1
                    name.startsWith("wlan") -> 2
                    else -> 3
                }
            }
        for (nif in ranked) {
            val name = nif.name.lowercase(Locale.US)
            if (SKIPPED_INTERFACE_PREFIXES.any { name.startsWith(it) }) continue
            val hardware = nif.hardwareAddress ?: continue
            val formatted = hardware.joinToString(":") { byte ->
                "%02x".format(Locale.US, byte.toInt() and 0xFF)
            }
            if (DriftMacFormat.isHardwareMac(formatted)) return formatted
        }
        return null
    }

    @Suppress("DEPRECATION")
    private fun wifiMac(): String? {
        val wifi = appContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager ?: return null
        val raw = runCatching { wifi.connectionInfo?.macAddress }.getOrNull()
        return raw.takeIf { DriftMacFormat.isHardwareMac(it) }?.let { DriftMacFormat.normalize(it) }
    }

    @Synchronized
    private fun persistedAppMac(): String? {
        val encoded = preferences.getString(KEY_APP_MAC, null) ?: return null
        val decoded = secrets.decrypt(encoded) ?: return null
        val normalized = DriftMacFormat.normalize(decoded) ?: return null
        // Stored fallback is an app-generated display identifier, never a hardware MAC.
        return normalized.takeUnless { DriftMacFormat.isHardwareMac(it) }
    }

    @Synchronized
    private fun persistAppMac(mac: String) {
        preferences.edit().putString(KEY_APP_MAC, secrets.encrypt(mac)).apply()
    }

    private companion object {
        const val PREFERENCES = "drift_mac_identity_v1"
        const val KEY_APP_MAC = "encrypted_app_mac"
        val SKIPPED_INTERFACE_PREFIXES = listOf(
            "dummy", "tun", "tap", "rmnet", "p2p", "aware", "ifb", "sit", "ip6", "lo",
        )
    }
}
