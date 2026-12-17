package com.drift.iptvplayer.data

/** Content labels hidden in kids profiles. */
object AdultContent {
    private val keywords = listOf("adult", "xxx", "porn", "pornography", "erotic", "18+", "18plus")

    fun isAdultCategory(name: String?): Boolean = containsAdultLabel(name)

    /** Check both provider category and title; providers do not label content consistently. */
    fun isAdultContent(title: String?, category: String?): Boolean =
        containsAdultLabel(title) || containsAdultLabel(category)

    private fun containsAdultLabel(value: String?): Boolean {
        if (value.isNullOrBlank()) return false
        val normalized = value.lowercase()
        val tokens = normalized.split(Regex("[^\\p{L}\\p{N}]+")).filter(String::isNotBlank)
        return keywords.any { keyword ->
            normalized.contains(keyword) || keyword in tokens
        }
    }

    fun <T> filterChannels(items: List<T>, hide: Boolean, group: (T) -> String?): List<T> =
        if (!hide) items else items.filterNot { isAdultCategory(group(it)) }
}
