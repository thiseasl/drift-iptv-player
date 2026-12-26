package com.drift.iptvplayer.data.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DriftMacFormatTest {
    @Test
    fun acceptsUniversallyAdministeredHardwareMac() {
        assertTrue(DriftMacFormat.isHardwareMac("A4:83:E7:12:34:56"))
        assertEquals("a4:83:e7:12:34:56", DriftMacFormat.normalize("A4-83-E7-12-34-56"))
    }

    @Test
    fun rejectsBlockedPlaceholderAndLocalAddresses() {
        assertFalse(DriftMacFormat.isHardwareMac("02:00:00:00:00:00"))
        assertFalse(DriftMacFormat.isHardwareMac("00:00:00:00:00:00"))
        assertFalse(DriftMacFormat.isHardwareMac("02:11:22:33:44:55"))
        assertFalse(DriftMacFormat.isHardwareMac(null))
        assertTrue(DriftMacFormat.isBlockedPlaceholder("02:00:00:00:00:00"))
    }

    @Test
    fun appMacFromDeviceIdIsStableMacFormatAndNotHardware() {
        val first = DriftMacFormat.appMacFromDeviceId("DRFT-TEST-1")
        val second = DriftMacFormat.appMacFromDeviceId("DRFT-TEST-1")
        assertEquals(first, second)
        assertTrue(first.matches(Regex("^[0-9a-f]{2}(:[0-9a-f]{2}){5}$")))
        assertFalse(DriftMacFormat.isHardwareMac(first))
        assertNotEquals(DriftMacFormat.BLOCKED_PLACEHOLDER, first)
        assertNotEquals(first, DriftMacFormat.appMacFromDeviceId("DRFT-TEST-2"))
    }
}
