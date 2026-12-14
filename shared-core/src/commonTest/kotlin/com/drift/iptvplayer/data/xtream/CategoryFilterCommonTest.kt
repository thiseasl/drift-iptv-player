package com.drift.iptvplayer.data.xtream

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class CategoryFilterCommonTest {

    @Test
    fun matchesCommonPrefixStyles() {
        assertEquals("NL", CategoryFilter.prefixCode("┃NL┃ NEDERLAND HD"))
        assertEquals("UK", CategoryFilter.prefixCode("| UK | SPORTS"))
        assertEquals("EN", CategoryFilter.prefixCode("[EN] Comedy"))
        assertEquals("NL", CategoryFilter.prefixCode("NL: Kids"))
        assertEquals("USA", CategoryFilter.prefixCode("│USA│ Movies"))
    }

    @Test
    fun filtersConfiguredCodesCaseInsensitively() {
        val filter = CategoryFilter.parse("nl, uk")

        assertTrue(filter.accepts("┃NL┃ NEDERLAND HD"))
        assertTrue(filter.accepts("|UK| SKY"))
        assertFalse(filter.accepts("┃DE┃ SPORT"))
        assertFalse(filter.accepts("Movies"))
        assertFalse(filter.accepts(null))
    }

    @Test
    fun emptyFilterAcceptsEverything() {
        val filter = CategoryFilter.parse("  ")

        assertFalse(filter.isEnabled)
        assertTrue(filter.accepts("Movies"))
        assertTrue(filter.accepts(null))
    }
}
