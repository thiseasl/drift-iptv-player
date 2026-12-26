package com.drift.iptvplayer.data.repo

import java.io.FilterInputStream
import java.io.IOException
import java.io.InputStream

internal const val MAX_PLAYLIST_BYTES: Long = 50L * 1024L * 1024L

internal class PlaylistTooLargeException : IOException("Playlist files must be 50 MB or smaller.")

internal const val MAX_XMLTV_BYTES: Long = 100L * 1024L * 1024L
internal class XmltvTooLargeException : IOException("The XMLTV feed exceeds the 100 MB download limit.")

/**
 * Caps bytes consumed even when a server omits Content-Length or streams indefinitely.
 * One extra byte is probed at the limit so an exactly-sized playlist remains valid.
 */
internal class SizeLimitedInputStream(
    input: InputStream,
    private val maximumBytes: Long = MAX_PLAYLIST_BYTES,
    private val tooLargeException: () -> IOException = { PlaylistTooLargeException() },
    private val onBytesRead: ((Long) -> Unit)? = null,
) : FilterInputStream(input) {
    private var bytesRead = 0L

    private fun reportProgress() {
        onBytesRead?.invoke(bytesRead)
    }

    init {
        require(maximumBytes >= 0) { "Maximum size cannot be negative." }
    }

    override fun read(): Int {
        if (bytesRead >= maximumBytes) {
            val next = super.read()
            if (next == -1) return -1
            throw tooLargeException()
        }
        val value = super.read()
        if (value != -1) {
            bytesRead++
            reportProgress()
        }
        return value
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (length == 0) return 0
        if (bytesRead >= maximumBytes) {
            val next = super.read()
            if (next == -1) return -1
            throw tooLargeException()
        }
        val remaining = (maximumBytes - bytesRead).coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
        val count = super.read(buffer, offset, minOf(length, remaining))
        if (count > 0) {
            bytesRead += count
            reportProgress()
        }
        return count
    }

    override fun skip(count: Long): Long {
        if (count <= 0) return 0
        if (bytesRead >= maximumBytes) {
            val next = super.read()
            if (next == -1) return 0
            throw tooLargeException()
        }
        val remaining = maximumBytes - bytesRead
        val skipped = super.skip(minOf(count, remaining))
        bytesRead += skipped
        if (skipped > 0) reportProgress()
        return skipped
    }

    override fun markSupported(): Boolean = false

    override fun mark(readLimit: Int) = Unit

    override fun reset() {
        throw IOException("Mark/reset is not supported by a size-limited playlist stream.")
    }
}
