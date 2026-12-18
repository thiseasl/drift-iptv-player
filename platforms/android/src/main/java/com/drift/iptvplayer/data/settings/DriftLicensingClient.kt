package com.drift.iptvplayer.data.settings

import android.content.Context
import android.os.Build
import com.drift.iptvplayer.BuildConfig
import com.drift.iptvplayer.data.remote.HttpClient
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject
import java.util.UUID

data class DriftRegisteredDevice(
    val databaseId: String,
    val activationCode: String,
)

data class DriftPairingLink(
    val activationUrl: String,
    val expiresAt: String,
)

/**
 * Registers this app installation with DRIFT's entitlement service.
 * The installation UUID is app-generated and stored locally. No network MAC, serial,
 * advertising identifier or other hardware identifier is read or transmitted.
 */
class DriftLicensingClient(context: Context) {
    private val appContext = context.applicationContext
    private val preferences = appContext.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
    private val secrets = SecretStorage()
    private val baseUrl = BuildConfig.DRIFT_SUPABASE_URL.trimEnd('/')
    private val anonKey = BuildConfig.DRIFT_SUPABASE_ANON_KEY
    private val jsonMediaType = "application/json; charset=utf-8".toMediaType()

    @Volatile
    private var cachedDevice: DriftRegisteredDevice? = null

    fun isConfigured(): Boolean =
        baseUrl.startsWith("https://") &&
            anonKey.isNotBlank() &&
            !baseUrl.contains("YOUR_PROJECT_REF")

    @Synchronized
    private fun installationId(): String {
        preferences.getString(KEY_INSTALLATION_ID, null)?.let { return it }
        val created = UUID.randomUUID().toString()
        preferences.edit().putString(KEY_INSTALLATION_ID, created).apply()
        return created
    }

    private fun request(
        path: String,
        payload: JSONObject,
        accessToken: String? = null,
    ): JSONObject {
        val builder = Request.Builder()
            .url("$baseUrl$path")
            .header("apikey", anonKey)
            .header("Content-Type", "application/json")
            .post(payload.toString().toRequestBody(jsonMediaType))
        if (accessToken != null) {
            builder.header("Authorization", "Bearer $accessToken")
        }

        HttpClient.licensing.newCall(builder.build()).execute().use { response ->
            val body = response.body?.string().orEmpty()
            val result = runCatching { JSONObject(body) }.getOrElse { JSONObject() }
            if (!response.isSuccessful) {
                val detail = result.optString("msg")
                    .ifBlank { result.optString("message") }
                    .ifBlank { result.optString("error") }
                throw IllegalStateException(
                    detail.ifBlank { "DRIFT service unavailable (HTTP ${response.code})." },
                )
            }
            return result
        }
    }

    private fun storeSession(session: JSONObject): JSONObject {
        val encoded = secrets.encrypt(session.toString())
        preferences.edit().putString(KEY_AUTH_SESSION, encoded).apply()
        return session
    }

    @Synchronized
    private fun session(): JSONObject {
        val saved = preferences.getString(KEY_AUTH_SESSION, null)
        if (saved != null) {
            val decrypted = secrets.decrypt(saved)
                ?: throw IllegalStateException(
                    "The saved DRIFT licensing session could not be unlocked. Do not reinstall the app; contact DRIFT support to protect your device licence.",
                )
            val parsed = runCatching { JSONObject(decrypted) }.getOrElse {
                throw IllegalStateException(
                    "The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.",
                )
            }
            val refreshToken = parsed.optString("refresh_token")
            check(refreshToken.isNotBlank()) {
                "The saved DRIFT licensing session is incomplete. Do not reinstall the app; contact DRIFT support to protect your device licence."
            }
            // Never replace an existing anonymous identity after a failed refresh.
            // A network timeout or invalidated token must not silently orphan a paid licence.
            return storeSession(
                request(
                    "/auth/v1/token?grant_type=refresh_token",
                    JSONObject().put("refresh_token", refreshToken),
                ),
            )
        }

        // Supabase anonymous sign-in creates a private auth identity for this installation.
        // Enable anonymous sign-ins in production Supabase Auth settings before release.
        return storeSession(
            request(
                "/auth/v1/signup",
                JSONObject().put("data", JSONObject().put("app", "DRIFT")),
            ),
        )
    }

    private fun function(name: String, payload: JSONObject): JSONObject {
        val auth = session()
        val token = auth.optString("access_token")
        check(token.isNotBlank()) { "DRIFT authentication did not return an access token." }
        return request("/functions/v1/$name", payload, token)
    }

    @Synchronized
    fun registerDevice(): DriftRegisteredDevice {
        cachedDevice?.let { return it }
        check(isConfigured()) { "DRIFT licensing is not configured in this build." }
        val platform = if (BuildConfig.FLAVOR == "mobile") "android" else "android_tv"
        val result = function(
            "device-register",
            JSONObject()
                .put("installationId", installationId())
                .put("platform", platform)
                .put("deviceName", Build.MODEL.take(120)),
        )
        val device = result.getJSONObject("device")
        return DriftRegisteredDevice(
            databaseId = device.getString("id"),
            activationCode = device.getString("deviceId"),
        ).also { cachedDevice = it }
    }

    fun createPairingLink(): DriftPairingLink {
        val device = registerDevice()
        val result = function(
            "pairing-create",
            JSONObject().put("deviceId", device.databaseId),
        )
        return DriftPairingLink(
            activationUrl = result.getString("activationUrl"),
            expiresAt = result.getString("expiresAt"),
        )
    }

    fun entitlementSummary(): String {
        val device = registerDevice()
        val result = function(
            "entitlement-snapshot",
            JSONObject().put("deviceId", device.databaseId),
        )
        val entitlement = result.getJSONObject("entitlement")
        return if (entitlement.optBoolean("active") && entitlement.optString("type") == "FREE_TRIAL") {
            "Your seven-day free DRIFT Premium trial is active. No payment is taken during the trial."
        } else if (entitlement.optBoolean("active")) {
            "DRIFT Premium active — ${entitlement.optString("type")}."
        } else {
            "This device is currently on the free player tier."
        }
    }

    private companion object {
        const val PREFERENCES = "drift_licensing_v1"
        const val KEY_INSTALLATION_ID = "installation_id"
        const val KEY_AUTH_SESSION = "encrypted_auth_session"
    }
}
