package com.drift.iptvplayer.data.settings

import java.net.URI

/** Validates user-supplied mobile source details before persisting them or starting network work. */
object MobileSourceValidator {
    fun validateM3uUrl(value: String): String? {
        if (value.isBlank()) return "Enter your M3U playlist URL."
        val uri = parseHttpUrl(value) ?: return "Enter a valid HTTP or HTTPS playlist URL."
        return if (uri.host.isNullOrBlank()) "The playlist URL must include a server host." else null
    }

    fun validateXtream(server: String, username: String, password: String): String? {
        if (server.isBlank()) return "Enter your Xtream server URL."
        val uri = parseHttpUrl(server) ?: return "Enter a valid HTTP or HTTPS Xtream server URL."
        if (uri.host.isNullOrBlank()) return "The Xtream server URL must include a server host."
        if (username.isBlank()) return "Enter your Xtream username."
        if (password.isBlank()) return "Enter your Xtream password."
        return null
    }

    private fun parseHttpUrl(value: String): URI? = runCatching {
        URI(value.trim()).takeIf {
            it.scheme.equals("http", ignoreCase = true) || it.scheme.equals("https", ignoreCase = true)
        }
    }.getOrNull()
}
