package com.drift.iptvplayer.ui.mobile

import com.drift.iptvplayer.data.AdultContent
import com.drift.iptvplayer.ui.channels.normalizeForSearch

/**
 * Pure catalogue filtering shared by the Android mobile UI and JVM tests.
 * Search is accent-insensitive and case-insensitive, matching the TV catalogue.
 */
internal object MobileCatalogueFilter {
    fun <T> filter(
        items: List<T>,
        selectedType: String,
        selectedGroup: String,
        search: String,
        favoriteIds: Set<String>,
        favoritesOnly: Boolean,
        kidsMode: Boolean,
        id: (T) -> String,
        type: (T) -> String,
        name: (T) -> String,
        group: (T) -> String?,
        radiosOnly: Boolean = false,
    ): List<T> {
        val needle = normalizeForSearch(search)
        return items.filter { item ->
            val itemGroup = group(item)
            val haystack = "${name(item)} ${itemGroup.orEmpty()}".lowercase()
            type(item) == selectedType &&
                (!kidsMode || !AdultContent.isAdultContent(name(item), itemGroup)) &&
                (!favoritesOnly || id(item) in favoriteIds) &&
                (selectedGroup == "All" || itemGroup?.trim() == selectedGroup) &&
                (!radiosOnly || haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")) &&
                (needle.isBlank() ||
                    normalizeForSearch(name(item)).contains(needle) ||
                    normalizeForSearch(itemGroup.orEmpty()).contains(needle))
        }
    }
}
