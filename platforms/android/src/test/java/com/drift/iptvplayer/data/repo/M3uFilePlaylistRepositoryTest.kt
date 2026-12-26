package com.drift.iptvplayer.data.repo

import com.drift.iptvplayer.data.ContentType
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.file.Files

class M3uFilePlaylistRepositoryTest {

    @Test
    fun `imports local M3U entries and reports catalogue counts`() = runTest {
        val file = Files.createTempFile("drift-playlist", ".m3u8").toFile()
        try {
            file.writeText(
                """
                #EXTM3U
                #EXTINF:-1 group-title="News",Live News
                https://example.test/live/news.m3u8
                #EXTINF:-1 group-title="Films",Movie
                https://example.test/movie/user/pass/123.mp4
                """.trimIndent(),
            )
            val progress = mutableListOf<ImportProgress>()

            val snapshot = M3uFilePlaylistRepository(file).fetch(null, null, progress::add)

            assertEquals(2, snapshot.channels.size)
            assertEquals(listOf(ContentType.TV, ContentType.MOVIE), snapshot.channels.map { it.type })
            assertEquals(ImportProgress.Stage.Downloading, progress.first().stage)
            assertTrue(progress.any { it.stage == ImportProgress.Stage.Downloading && it.totalBytes != null && it.bytesRead == it.totalBytes })
            assertEquals(
                listOf(
                    ImportProgress(ImportProgress.Stage.Live, 1),
                    ImportProgress(ImportProgress.Stage.Movies, 1),
                    ImportProgress(ImportProgress.Stage.Series, 0),
                ),
                progress.filter { it.stage != ImportProgress.Stage.Downloading },
            )
        } finally {
            file.delete()
        }
    }

    @Test
    fun `missing local playlist returns actionable error`() = runTest {
        val missing = Files.createTempDirectory("drift-missing").resolve("missing.m3u8").toFile()

        val failure = runCatching {
            M3uFilePlaylistRepository(missing).fetch(null, null)
        }.exceptionOrNull()

        assertTrue(failure?.message.orEmpty().contains("missing", ignoreCase = true))
        missing.parentFile?.delete()
    }

    @Test
    fun `empty playlist is rejected`() = runTest {
        val file = Files.createTempFile("drift-empty", ".m3u8").toFile()
        try {
            file.writeText("#EXTM3U\n")

            val failure = runCatching {
                M3uFilePlaylistRepository(file).fetch(null, null)
            }.exceptionOrNull()

            assertTrue(failure?.message.orEmpty().contains("no valid M3U entries"))
        } finally {
            file.delete()
        }
    }
}
