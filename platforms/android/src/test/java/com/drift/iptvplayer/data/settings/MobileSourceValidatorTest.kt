package com.drift.iptvplayer.data.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class MobileSourceValidatorTest {
    @Test
    fun acceptsHttpAndHttpsPlaylistUrls() {
        assertNull(MobileSourceValidator.validateM3uUrl("https://provider.example/list.m3u"))
        assertNull(MobileSourceValidator.validateM3uUrl(" http://provider.example:8080/get.php?type=m3u "))
    }

    @Test
    fun rejectsBlankAndNonHttpPlaylistUrls() {
        assertEquals("Enter your M3U playlist URL.", MobileSourceValidator.validateM3uUrl("  "))
        assertEquals("Enter a valid HTTP or HTTPS playlist URL.", MobileSourceValidator.validateM3uUrl("file:///tmp/list.m3u"))
        assertEquals("Enter a valid HTTP or HTTPS playlist URL.", MobileSourceValidator.validateM3uUrl("https://"))
    }

    @Test
    fun rejectsOutOfRangePortsForPlaylistAndXtreamUrls() {
        assertEquals(
            "Enter a valid HTTP or HTTPS playlist URL.",
            MobileSourceValidator.validateM3uUrl("https://provider.example:65536/list.m3u"),
        )
        assertEquals(
            "Enter a valid HTTP or HTTPS playlist URL.",
            MobileSourceValidator.validateM3uUrl("https://provider.example:0/list.m3u"),
        )
        assertEquals(
            "Enter a valid HTTP or HTTPS Xtream server URL.",
            MobileSourceValidator.validateXtream("https://provider.example:70000", "user", "pass"),
        )
    }

    @Test
    fun validatesXtreamServerAndCredentials() {
        assertNull(MobileSourceValidator.validateXtream("https://provider.example:8443", "user", "pass"))
        assertEquals("Enter your Xtream server URL.", MobileSourceValidator.validateXtream("", "user", "pass"))
        assertEquals("Enter your Xtream username.", MobileSourceValidator.validateXtream("https://provider.example", " ", "pass"))
        assertEquals("Enter your Xtream password.", MobileSourceValidator.validateXtream("https://provider.example", "user", " "))
        assertEquals("Enter a valid HTTP or HTTPS Xtream server URL.", MobileSourceValidator.validateXtream("provider.example", "user", "pass"))
        assertEquals(
            "Enter the Xtream server address without embedded credentials, query parameters or fragments.",
            MobileSourceValidator.validateXtream("https://user:pass@provider.example", "user", "pass"),
        )
        assertEquals(
            "Enter the Xtream server address without embedded credentials, query parameters or fragments.",
            MobileSourceValidator.validateXtream("https://provider.example?token=secret", "user", "pass"),
        )
        assertEquals(
            "Enter the Xtream server address without embedded credentials, query parameters or fragments.",
            MobileSourceValidator.validateXtream("https://provider.example#fragment", "user", "pass"),
        )
    }
}
