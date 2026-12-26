package com.drift.iptvplayer.data.repo

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.InputStreamReader
import java.nio.charset.StandardCharsets
import com.drift.iptvplayer.data.m3u.M3uParser
import com.drift.iptvplayer.data.ContentType
import okhttp3.OkHttpClient
import okhttp3.Request

class M3uPlaylistRepository(
    private val url: String,
    private val httpClient: OkHttpClient,
) : PlaylistRepository {

    override suspend fun fetch(
        etag: String?,
        lastModified: String?,
        onProgress: (ImportProgress) -> Unit,
    ): PlaylistSnapshot =
        withContext(Dispatchers.IO) {
            onProgress(ImportProgress(ImportProgress.Stage.Downloading, 0))
            val request = Request.Builder()
                .url(url)
                .apply {
                    if (etag != null) header("If-None-Match", etag)
                    if (lastModified != null) header("If-Modified-Since", lastModified)
                }
                .build()

            httpClient.newCall(request).execute().use { response ->
                if (response.code == 304) {
                    return@withContext PlaylistSnapshot(channels = emptyList(), notModified = true)
                }
                if (!response.isSuccessful) {
                    error("Playlist HTTP ${response.code}")
                }
                val body = response.body ?: error("Lege playlist")
                if (body.contentLength() > MAX_PLAYLIST_BYTES) throw PlaylistTooLargeException()
                val totalBytes = body.contentLength().takeIf { it > 0 }
                onProgress(ImportProgress(ImportProgress.Stage.Downloading, 0, 0, totalBytes))
                var lastReported = 0L
                val channels = body.byteStream().use { input ->
                    SizeLimitedInputStream(input, onBytesRead = { read ->
                        if (read == totalBytes || read - lastReported >= 32_768) {
                            lastReported = read
                            onProgress(ImportProgress(ImportProgress.Stage.Downloading, 0, read, totalBytes))
                        }
                    }).use { bounded ->
                        InputStreamReader(bounded, StandardCharsets.UTF_8).buffered().useLines { M3uParser.parse(it) }
                    }
                }
                // M3U files contain all content types in one document. Report the resulting
                // counts by catalogue section so the mobile UI can show the same import stages
                // as the Xtream flow rather than presenting every item as a live channel.
                onProgress(ImportProgress(ImportProgress.Stage.Live, channels.count { it.type == ContentType.TV }))
                onProgress(ImportProgress(ImportProgress.Stage.Movies, channels.count { it.type == ContentType.MOVIE }))
                onProgress(ImportProgress(ImportProgress.Stage.Series, channels.count { it.type == ContentType.SERIES }))
                PlaylistSnapshot(
                    channels = channels,
                    etag = response.header("ETag"),
                    lastModified = response.header("Last-Modified"),
                )
            }
        }
}

/** Reads an M3U playlist copied into the app's private storage by the document picker. */
class M3uFilePlaylistRepository(
    private val file: java.io.File,
) : PlaylistRepository {
    override suspend fun fetch(
        etag: String?,
        lastModified: String?,
        onProgress: (ImportProgress) -> Unit,
    ): PlaylistSnapshot = withContext(Dispatchers.IO) {
        onProgress(ImportProgress(ImportProgress.Stage.Downloading, 0))
        require(file.isFile && file.canRead()) { "Imported playlist file is missing. Please import it again." }
        if (file.length() > MAX_PLAYLIST_BYTES) throw PlaylistTooLargeException()
        val totalBytes = file.length().takeIf { it > 0 }
        onProgress(ImportProgress(ImportProgress.Stage.Downloading, 0, 0, totalBytes))
        var lastReported = 0L
        val channels = file.inputStream().use { input ->
            SizeLimitedInputStream(input, onBytesRead = { read ->
                if (read == totalBytes || read - lastReported >= 32_768) {
                    lastReported = read
                    onProgress(ImportProgress(ImportProgress.Stage.Downloading, 0, read, totalBytes))
                }
            }).use { bounded ->
                InputStreamReader(bounded, Charsets.UTF_8).buffered().useLines { M3uParser.parse(it) }
            }
        }
        require(channels.isNotEmpty()) { "The selected file contains no valid M3U entries." }
        onProgress(ImportProgress(ImportProgress.Stage.Live, channels.count { it.type == ContentType.TV }))
        onProgress(ImportProgress(ImportProgress.Stage.Movies, channels.count { it.type == ContentType.MOVIE }))
        onProgress(ImportProgress(ImportProgress.Stage.Series, channels.count { it.type == ContentType.SERIES }))
        PlaylistSnapshot(channels = channels)
    }
}
