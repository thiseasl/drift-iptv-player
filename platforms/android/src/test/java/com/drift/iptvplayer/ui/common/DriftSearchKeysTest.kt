package com.drift.iptvplayer.ui.common

import org.junit.Assert.assertEquals
import org.junit.Test

class DriftSearchKeysTest {
    @Test
    fun appendsLettersAndSpace() {
        var query = ""
        query = DriftSearchKeys.apply(query, "E")
        query = DriftSearchKeys.apply(query, "R")
        query = DriftSearchKeys.apply(query, "T")
        query = DriftSearchKeys.apply(query, "SPACE")
        query = DriftSearchKeys.apply(query, "2")
        assertEquals("ERT 2", query)
    }

    @Test
    fun backspaceAndClear() {
        assertEquals("MEG", DriftSearchKeys.apply("MEGA", "BACK"))
        assertEquals("", DriftSearchKeys.apply("MEGA", "CLEAR"))
        assertEquals("", DriftSearchKeys.apply("", "BACK"))
    }
}
