package com.drift.iptvplayer.data.xtream

import org.junit.Assert.assertEquals
import org.junit.Test

class XtreamUrlsTest {

    @Test
    fun `builds plain stream urls unchanged`() {
        assertEquals(
            "http://host.tv:8080/live/user/pass/123.ts",
            XtreamUrls.stream("http://host.tv:8080/", "live", "user", "pass", "123.ts"),
        )
    }

    @Test(expected = IllegalArgumentException::class)
    fun `rejects invalid server URLs for stream paths`() {
        XtreamUrls.stream("host.tv", "live", "user", "pass", "1.ts")
    }

    @Test(expected = IllegalArgumentException::class)
    fun `rejects invalid server URLs for catch-up paths`() {
        XtreamUrls.timeshift(
            "host.tv",
            "user",
            "pass",
            "1",
            1_777_000_000_000L,
            60,
            java.time.ZoneId.of("UTC"),
        )
    }

    @Test
    fun `encodes path separators as data inside each credential segment`() {
        assertEquals(
            "https://provider.test/base/live/user%2Fname/pass%3Fword/part%2Fone.ts",
            XtreamUrls.stream(
                "https://provider.test/base/",
                "live",
                "user/name",
                "pass?word",
                "part/one.ts",
            ),
        )
    }

    @Test
    fun `formats catch-up time in the provider timezone`() {
        assertEquals(
            "http://host.tv/timeshift/user/pass/60/2026-01-02:03-04/42.m3u8",
            XtreamUrls.timeshift(
                "http://host.tv",
                "user",
                "pass",
                "42",
                java.time.Instant.parse("2026-01-02T01:04:00Z").toEpochMilli(),
                60,
                java.time.ZoneId.of("Europe/Athens"),
            ),
        )
    }

    @Test
    fun `encodes credentials with reserved characters`() {
        assertEquals(
            "http://host.tv/movie/us%20er/p%23ss%2Fw/9.mkv",
            XtreamUrls.stream("http://host.tv", "movie", "us er", "p#ss/w", "9.mkv"),
        )
    }
    @Test
    fun `rejects credentials query and fragment embedded in Xtream base URL`() {
        listOf(
            "https://user:pass@provider.example",
            "https://provider.example?token=secret",
            "https://provider.example#fragment",
        ).forEach { host ->
            try {
                XtreamUrls.stream(host, "live", "user", "pass", "1.ts")
                throw AssertionError("Expected invalid Xtream server URL to be rejected: $host")
            } catch (error: IllegalArgumentException) {
                assertEquals("Invalid Xtream server URL", error.message)
            }
        }
    }

}