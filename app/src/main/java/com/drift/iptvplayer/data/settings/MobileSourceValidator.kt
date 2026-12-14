package com.drift.iptvplayer.data.settings

import java.net.URI

/** Validates user-supplied mobile source details before persisting them or starting network work. */
object MobileSourceValidator {
    fun validateM3uUrl(value: String): String? {
        if (value.isBlank()) return "Enter your M3U playlist URL."
        parseHttpUrl(value) ?: return "Enter a valid HTTP or HTTPS playlist URL."
        return null
    }

    fun validateXtream(server: String, username: String, password: String): String? {
        if (server.isBlank()) return "Enter your Xtream server URL."
        parseHttpUrl(server) ?: return "Enter a valid HTTP or HTTPS Xtream server URL."
        if (username.isBlank()) return "Enter your Xtream username."
        if (password.isBlank()) return "Enter your Xtream password."
        return null
    }

    private fun parseHttpUrl(value: String): URI? = runCatching {
        URI(value.trim()).takeIf {
            (it.scheme.equals("http", ignoreCase = true) || it.scheme.equals("https", ignoreCase = true)) &&
                !it.host.isNullOrBlank()
        }
    }.getOrNull()
}
