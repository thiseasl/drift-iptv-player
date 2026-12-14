package com.drift.iptvplayer.ui.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LanguageChoicesTest {
    @Test
    fun exposesEveryIso639LanguageWithoutDuplicates() {
        assertTrue("Expected a broad language catalogue", LanguageChoices.size > 100)
        assertEquals(LanguageChoices.size, LanguageChoices.toSet().size)
        assertTrue(listOf("en", "es", "fr", "de", "el", "ar", "hi", "zh").all(LanguageChoices::contains))
    }
}
