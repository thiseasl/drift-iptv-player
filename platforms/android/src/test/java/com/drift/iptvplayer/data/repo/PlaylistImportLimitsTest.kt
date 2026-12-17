package com.drift.iptvplayer.data.repo

import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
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
    fun `bounds bulk reads and detects overflow on the next read`() {
        val input = byteArrayOf(1, 2, 3, 4)
        val buffer = ByteArray(5)

        val limited = SizeLimitedInputStream(ByteArrayInputStream(input), maximumBytes = 3)
        assertEquals(3, limited.read(buffer, 1, 4))
        assertArrayEquals(byteArrayOf(0, 1, 2, 3, 0), buffer)
        assertTrue(runCatching { limited.read() }.exceptionOrNull() is PlaylistTooLargeException)
    }

    @Test
    fun `skip never bypasses the configured byte limit`() {
        val limited = SizeLimitedInputStream(
            ByteArrayInputStream(byteArrayOf(1, 2, 3, 4)),
            maximumBytes = 3,
        )

        assertEquals(3L, limited.skip(10))
        assertTrue(runCatching { limited.read() }.exceptionOrNull() is PlaylistTooLargeException)
    }

    @Test
    fun `allows skipping an exactly sized stream`() {
        val limited = SizeLimitedInputStream(
            ByteArrayInputStream(byteArrayOf(1, 2, 3)),
            maximumBytes = 3,
        )

        assertEquals(3L, limited.skip(10))
        assertEquals(-1, limited.read())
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
