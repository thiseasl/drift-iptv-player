package com.drift.iptvplayer.data.remote

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class HttpClientTest {

    @Test
    fun `IPTV provider client does not use a disk cache`() {
        assertNull(HttpClient.iptvProvider.cache)
    }

    @Test
    fun `redacts credentials in query strings and stream paths`() {
        assertEquals(
            "--> GET http://h/player_api.php?username=***&password=***&action=get_live_streams",
            HttpClient.redact("--> GET http://h/player_api.php?username=jan&password=geheim&action=get_live_streams"),
        )
        assertEquals(
            "--> GET http://h/live/***/***/1.ts",
            HttpClient.redact("--> GET http://h/live/jan/geheim/1.ts"),
        )
    }

    @Test
    fun `redacts short user and pass query parameter names`() {
        assertEquals(
            "https://provider/list?user=***&pass=***",
            HttpClient.redact("https://provider/list?user=alice&pass=secret"),
        )
    }

    @Test
    fun `sanitizes and bounds provider error messages`() {
        val error = IllegalStateException(
            "Request failed: https://provider/get.php?username=alice&password=secret"
        )

        assertEquals(
            "Request failed: https://provider/get.php?username=***&password=***",
            HttpClient.safeErrorMessage(error),
        )
        assertEquals(240, HttpClient.safeErrorMessage(IllegalStateException("x".repeat(300))).length)
    }

    @Test
    fun `redacts auth tokens and URL user info`() {
        assertEquals(
            "--> GET https://***:***@host/api?access_token=***&api_key=***",
            HttpClient.redact("--> GET https://user:secret@host/api?access_token=eyJhbGci&api_key=abc123"),
        )
    }
}
