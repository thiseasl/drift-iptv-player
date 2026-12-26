package com.drift.iptvplayer.data.settings

import android.content.Context
import android.os.Build
import com.drift.iptvplayer.BuildConfig
import com.drift.iptvplayer.R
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
 * The installation UUID is app-generated and stored locally. Licensing does not
 * transmit a MAC, serial, advertising identifier or other hardware identifier.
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

    /**
     * Stable seed for the on-screen app MAC when the OS hides the hardware MAC.
     * Prefers the registered Device ID; otherwise uses the local installation UUID.
     */
    fun localDeviceSeed(): String {
        cachedDevice?.activationCode?.takeIf { it.isNotBlank() }?.let { return it }
        return installationId()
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
                    detail.ifBlank { appContext.getString(R.string.premium_service_unavailable, response.code) },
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
                    appContext.getString(R.string.premium_session_unlock_failed),
                )
            val parsed = runCatching { JSONObject(decrypted) }.getOrElse {
                throw IllegalStateException(
                    appContext.getString(R.string.premium_session_unreadable),
                )
            }
            val refreshToken = parsed.optString("refresh_token")
            check(refreshToken.isNotBlank()) {
                appContext.getString(R.string.premium_session_incomplete)
            }
            // Never replace an existing anonymous identity after a failed refresh.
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
        check(token.isNotBlank()) { appContext.getString(R.string.premium_missing_access_token) }
        return request("/functions/v1/$name", payload, token)
    }

    @Synchronized
    fun registerDevice(): DriftRegisteredDevice {
        cachedDevice?.let { return it }
        check(isConfigured()) { appContext.getString(R.string.premium_not_configured_build) }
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
        val snapshot = refreshEntitlement()
        return if (snapshot.active && snapshot.type == "FREE_TRIAL") {
            appContext.getString(R.string.premium_trial_active)
        } else if (snapshot.active) {
            appContext.getString(R.string.premium_active_type, snapshot.type)
        } else {
            appContext.getString(R.string.premium_free_tier)
        }
    }

    fun refreshEntitlement(): DriftEntitlementSnapshot {
        val device = registerDevice()
        val result = function(
            "entitlement-snapshot",
            JSONObject().put("deviceId", device.databaseId),
        )
        val entitlement = result.getJSONObject("entitlement")
        val snapshot = DriftEntitlementSnapshot(
            type = entitlement.optString("type").ifBlank { "FREE" },
            active = entitlement.optBoolean("active"),
            expiresAt = entitlement.optString("expiresAt").takeIf { it.isNotBlank() && it != "null" },
        )
        persistSnapshot(snapshot)
        return snapshot
    }

    fun cachedEntitlement(): DriftEntitlementSnapshot? {
        val raw = preferences.getString(KEY_ENTITLEMENT, null) ?: return null
        val parsed = runCatching { JSONObject(raw) }.getOrNull() ?: return null
        return DriftEntitlementSnapshot(
            type = parsed.optString("type").ifBlank { "FREE" },
            active = parsed.optBoolean("active"),
            expiresAt = parsed.optString("expiresAt").takeIf { it.isNotBlank() && it != "null" },
        )
    }

    fun playbackAllowed(): Boolean =
        DriftEntitlementGate.playbackAllowed(isConfigured(), cachedEntitlement())

    private fun persistSnapshot(snapshot: DriftEntitlementSnapshot) {
        preferences.edit().putString(
            KEY_ENTITLEMENT,
            JSONObject()
                .put("type", snapshot.type)
                .put("active", snapshot.active)
                .put("expiresAt", snapshot.expiresAt ?: JSONObject.NULL)
                .toString(),
        ).apply()
    }

    private companion object {
        const val PREFERENCES = "drift_licensing_v1"
        const val KEY_INSTALLATION_ID = "installation_id"
        const val KEY_AUTH_SESSION = "encrypted_auth_session"
        const val KEY_ENTITLEMENT = "entitlement_snapshot_v1"
    }
}
