package com.drift.iptvplayer.ui.categories

import com.drift.iptvplayer.data.Channel
import com.drift.iptvplayer.data.ContentType
import org.junit.Assert.assertEquals
import org.junit.Test

class CategoryKidsFilterTest {
    private val items = listOf(
        Channel("1", "Kids Cartoon", null, "Kids", "http://x/1", null, ContentType.TV),
        Channel("2", "Adult XXX", null, "Movies", "http://x/2", null, ContentType.MOVIE),
        Channel("3", "Late Night", null, "Adult", "http://x/3", null, ContentType.TV),
    )

    @Test
    fun kidsModeHidesAdultTitlesAndCategories() {
        assertEquals(listOf("1"), items.filterKids(true).map { it.id })
        assertEquals(listOf("1", "2", "3"), items.filterKids(false).map { it.id })
    }
}
