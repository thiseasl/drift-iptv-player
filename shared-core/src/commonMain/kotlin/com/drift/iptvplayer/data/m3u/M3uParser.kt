package com.drift.iptvplayer.data.m3u

import com.drift.iptvplayer.data.Channel
import com.drift.iptvplayer.data.ContentType

/**
 * Platform-neutral M3U/M3U8 extended-playlist parser.
 *
 * Supports the common shape:
 *   #EXTINF:-1 tvg-id="..." tvg-logo="..." group-title="...",Channel Name
 *   http://host/path
 *
 * Attributes are best-effort: unknown keys are ignored, missing keys become null.
 *
 * IDs are derived from content, not position, so inserting a channel upstream doesn't
 * shift every other channel's ID (which would orphan favourites and watch progress):
 *  - `tvg-id` when present; repeated IDs receive #2, #3 suffixes.
 *  - otherwise name#<hex hash of the stream URL>.
 *
 * This implementation intentionally uses Kotlin common APIs only so the same parser
 * can be compiled for the configured Android and Apple targets.
 */
object M3uParser {

    /** Prevents oversized but byte-valid playlists from exhausting device memory. */
    const val MAX_ENTRIES = 250_000

    private val attrRegex = Regex("""([a-zA-Z0-9_-]+)="([^"]*)"""")

    fun parse(content: String): List<Channel> = parse(content.lineSequence())

    fun parse(lines: Sequence<String>, maximumEntries: Int = MAX_ENTRIES): List<Channel> {
        require(maximumEntries > 0) { "Maximum playlist entries must be positive." }
        val channels = mutableListOf<Channel>()
        val usedIds = HashMap<String, Int>()
        val allocatedIds = HashSet<String>()
        var pending: PendingEntry? = null
        var groupFromExtGrp: String? = null

        for (raw in lines) {
            val line = raw.trim()
            if (line.isEmpty()) continue
            when {
                line.startsWith("#EXTM3U") -> continue
                line.startsWith("#EXTINF") -> {
                    pending = parseExtInf(line)
                    groupFromExtGrp = null
                }
                line.startsWith("#EXTGRP:") -> groupFromExtGrp = line.substringAfter(':').trim().ifBlank { null }
                line.startsWith("#") -> continue
                else -> {
                    val entry = pending ?: continue
                    val withGroup = if (entry.group == null && groupFromExtGrp != null) {
                        entry.copy(group = groupFromExtGrp)
                    } else entry
                    require(channels.size < maximumEntries) {
                        "Playlist exceeds the maximum of $maximumEntries entries."
                    }
                    channels += withGroup.toChannel(line, usedIds, allocatedIds)
                    pending = null
                    groupFromExtGrp = null
                }
            }
        }
        return channels
    }

    private fun parseExtInf(line: String): PendingEntry {
        val commaIdx = indexOfNameSeparator(line)
        val header = if (commaIdx >= 0) line.substring(0, commaIdx) else line
        val name = if (commaIdx >= 0) line.substring(commaIdx + 1).trim() else ""
        val attrs = attrRegex.findAll(header).associate { it.groupValues[1] to it.groupValues[2] }
        return PendingEntry(
            name = name,
            tvgId = attrs["tvg-id"]?.takeIf { it.isNotBlank() },
            logo = attrs["tvg-logo"]?.takeIf { it.isNotBlank() },
            group = attrs["group-title"]?.takeIf { it.isNotBlank() },
        )
    }

    /** First comma outside a quoted attribute value — group-title="News, Sports" is legal. */
    private fun indexOfNameSeparator(line: String): Int {
        var inQuotes = false
        line.forEachIndexed { i, c ->
            when {
                c == '"' -> inQuotes = !inQuotes
                c == ',' && !inQuotes -> return i
            }
        }
        return -1
    }

    private fun typeFor(url: String): ContentType {
        val path = url.substringBefore('?').substringBefore('#').lowercase()
        return when {
            path.contains("/movie/") -> ContentType.MOVIE
            path.contains("/series/") -> ContentType.SERIES
            else -> ContentType.TV
        }
    }

    private data class PendingEntry(
        val name: String,
        val tvgId: String?,
        val logo: String?,
        val group: String?,
    ) {
        fun toChannel(
            url: String,
            usedIds: HashMap<String, Int>,
            allocatedIds: MutableSet<String>,
        ): Channel {
            val base = tvgId ?: "${name.lowercase()}#${url.stableJavaHashHex()}"
            var seen = (usedIds[base] ?: 0) + 1
            var id = if (seen == 1) base else "$base#$seen"
            // Explicit tvg-id values can collide with generated duplicate suffixes (for
            // example, a real tvg-id of "news#2" after two entries with tvg-id "news").
            // Track every allocated ID globally and keep advancing until it is unique.
            while (!allocatedIds.add(id)) {
                seen++
                id = "$base#$seen"
            }
            usedIds[base] = seen
            return Channel(
                id = id,
                name = name.ifBlank { "Kanaal ${usedIds.size}" },
                logoUrl = logo,
                groupTitle = group,
                streamUrl = url,
                epgChannelId = tvgId,
                type = typeFor(url),
            )
        }
    }
}

/**
 * Reproduces java.lang.String.hashCode + Integer.toHexString exactly using common Kotlin
 * operations, preserving IDs already stored by the Android application across migration.
 */
private fun String.stableJavaHashHex(): String {
    var hash = 0
    for (character in this) {
        hash = 31 * hash + character.code
    }
    return hash.toUInt().toString(16)
}
