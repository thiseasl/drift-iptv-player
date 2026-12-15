package com.drift.iptvplayer.data.repo

import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayInputStream
import java.nio.file.Files
import java.io.RandomAccessFile

class PlaylistImportLimitsTest {
    @Test
    fun `allows a stream exactly at the configured limit`() {
        val input = byteArrayOf(1, 2, 3)

        val actual = SizeLimitedInputStream(ByteArrayInputStream(input), maximumBytes = 3).use { it.readBytes() }

        assertArrayEquals(input, actual)
    }

    @Test
    fun `rejects a stream that exceeds the limit when content length is unknown`() {
        val input = byteArrayOf(1, 2, 3, 4)

        val failure = runCatching {
            SizeLimitedInputStream(ByteArrayInputStream(input), maximumBytes = 3).use { it.readBytes() }
        }.exceptionOrNull()

        assertTrue(failure is PlaylistTooLargeException)
    }

    @Test
    fun `uses a dedicated XMLTV size error for oversized feeds`() {
        val failure = runCatching {
            SizeLimitedInputStream(
                ByteArrayInputStream(byteArrayOf(1, 2, 3, 4)),
                maximumBytes = 3,
                tooLargeException = ::XmltvTooLargeException,
            ).use { it.readBytes() }
        }.exceptionOrNull()

        assertTrue(failure is XmltvTooLargeException)
    }
    @Test
    fun `rejects oversized imported files before parsing`() = runTest {
        val file = Files.createTempFile("drift-oversized", ".m3u8").toFile()
        try {
            RandomAccessFile(file, "rw").use { it.setLength(MAX_PLAYLIST_BYTES + 1) }

            val failure = runCatching {
                M3uFilePlaylistRepository(file).fetch(null, null)
            }.exceptionOrNull()

            assertTrue(failure is PlaylistTooLargeException)
        } finally {
            file.delete()
        }
    }
}
