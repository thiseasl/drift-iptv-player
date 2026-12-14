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
    fun `redacts auth tokens and URL user info`() {
        assertEquals(
            "--> GET https://***:***@host/api?access_token=***&api_key=***",
            HttpClient.redact("--> GET https://user:secret@host/api?access_token=eyJhbGci&api_key=abc123"),
        )
    }
}
