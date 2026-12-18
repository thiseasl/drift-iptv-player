package com.drift.iptvplayer.data.remote

import android.content.Context
import android.util.Log
import com.jakewharton.retrofit2.converter.kotlinx.serialization.asConverterFactory
import kotlinx.serialization.json.Json
import com.drift.iptvplayer.BuildConfig
import okhttp3.Cache
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.logging.HttpLoggingInterceptor
import retrofit2.Retrofit
import java.io.File
import java.util.concurrent.TimeUnit

object HttpClient {

    private const val TAG = "DriftHttpClient"

    val json: Json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        coerceInputValues = true
    }

    /**
     * Holds the lazily-constructed OkHttp instance. Initialised via [init] from IptvApp so the
     * disk cache can live under the app's cache dir. Falls back to an un-cached builder if
     * anything touches `okHttp` before init — we never want a NPE to crash feature code.
     */
    @Volatile private var _okHttp: OkHttpClient? = null

    val okHttp: OkHttpClient
        get() = _okHttp ?: buildUncached().also { _okHttp = it }

    fun init(context: Context) {
        if (_okHttp != null) return
        // Older versions cached IPTV GET requests whose URLs contained provider credentials.
        // Remove that legacy cache before creating a cache reserved for non-provider traffic.
        val legacyCacheDir = File(context.cacheDir, "http")
        if (legacyCacheDir.exists() && !legacyCacheDir.deleteRecursively()) {
            Log.w(TAG, "Could not clear the legacy HTTP cache")
        }
        val cacheDir = File(context.cacheDir, "http_non_provider_v1").apply { mkdirs() }
        _okHttp = OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(120, TimeUnit.SECONDS)
            // Keep the disk cache for non-provider requests only. IPTV provider requests
            // carry credentials in query parameters or URL paths and use [iptvProvider] below.
            .cache(Cache(cacheDir, 20L * 1024 * 1024))
            .addInterceptor(loggingInterceptor())
            .build()
    }

    /**
     * IPTV provider requests often include usernames, passwords or signed playlist URLs in
     * the request URL. Do not persist provider request metadata or responses in the shared
     * disk cache; the provider client still shares the connection pool and redacting logger.
     */
    val iptvProvider: OkHttpClient by lazy {
        okHttp.newBuilder().cache(null).build()
    }

    /**
     * Short-lived client for account, device-registration and entitlement requests.
     * Licensing calls must fail promptly rather than leave activation screens spinning
     * behind the longer IPTV metadata timeout.
     */
    val licensing: OkHttpClient by lazy {
        okHttp.newBuilder()
            .cache(null)
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(15, TimeUnit.SECONDS)
            .writeTimeout(15, TimeUnit.SECONDS)
            .callTimeout(15, TimeUnit.SECONDS)
            .build()
    }

    private fun buildUncached(): OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(120, TimeUnit.SECONDS)
        .addInterceptor(loggingInterceptor())
        .build()

    private val credentialQuery = Regex(
        """((?:username|user|password|pass|token|access_token|api[_-]?key|apikey|api[_-]?secret|client_secret|authorization|auth|secret|session)=)[^&\s]*""",
        RegexOption.IGNORE_CASE,
    )
    private val credentialPath = Regex(
        """(/(?:live|movie|series|timeshift)/)[^/?#\s]+/[^/?#\s]+/""",
        RegexOption.IGNORE_CASE,
    )
    private val credentialUserInfo = Regex(
        """(https?://)[^/@\s:]+:[^/@\s]+@""",
        RegexOption.IGNORE_CASE,
    )

    /** Scrubs credentials from query strings, URL user-info and Xtream stream paths. */
    internal fun redact(line: String): String = line
        .replace(credentialUserInfo) { match -> "${match.groupValues[1]}***:***@" }
        .replace(credentialQuery) { match -> "${match.groupValues[1]}***" }
        .replace(credentialPath) { match -> "${match.groupValues[1]}***/***/" }

    /**
     * Safe, bounded error text for logs and UI. Do not log Throwable objects from provider
     * requests: their messages or nested causes can contain credential-bearing request URLs.
     */
    internal fun safeErrorMessage(error: Throwable): String {
        val detail = redact(error.message.orEmpty()).trim()
        return (detail.ifBlank { error.javaClass.simpleName }).take(MAX_ERROR_MESSAGE_LENGTH)
    }

    private const val MAX_ERROR_MESSAGE_LENGTH = 240

    private fun loggingInterceptor(): HttpLoggingInterceptor =
        HttpLoggingInterceptor { message -> Log.i("OkHttp", redact(message)) }.apply {
            level = if (BuildConfig.DEBUG) HttpLoggingInterceptor.Level.BASIC
            else HttpLoggingInterceptor.Level.NONE
        }

    /**
     * Client for media playback: no disk cache (video segments would churn the API cache)
     * and a shorter read timeout so a stalled live stream surfaces as an error quickly.
     */
    val streaming: OkHttpClient by lazy {
        okHttp.newBuilder()
            .cache(null)
            .readTimeout(30, TimeUnit.SECONDS)
            .build()
    }

    fun retrofitFor(baseUrl: String, client: OkHttpClient = okHttp): Retrofit {
        val normalised = if (baseUrl.endsWith("/")) baseUrl else "$baseUrl/"
        return Retrofit.Builder()
            .baseUrl(normalised)
            .client(client)
            .addConverterFactory(json.asConverterFactory("application/json".toMediaType()))
            .build()
    }
}
