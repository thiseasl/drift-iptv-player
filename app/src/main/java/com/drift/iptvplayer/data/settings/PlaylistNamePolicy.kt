package com.drift.iptvplayer.data.settings

/** Shared validation for user-visible saved playlist names. */
internal object PlaylistNamePolicy {
    const val MAX_LENGTH = 80

    fun normalize(candidate: String, existingNames: Iterable<String> = emptyList()): String {
        val normalized = candidate.trim()
        require(normalized.isNotEmpty()) { "Playlist name is required." }
        require(normalized.length <= MAX_LENGTH) { "Playlist names must be $MAX_LENGTH characters or fewer." }
        require(existingNames.none { it.equals(normalized, ignoreCase = true) }) {
            "A playlist with this name already exists."
        }
        return normalized
    }
}
