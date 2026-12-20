package com.drift.iptvplayer.data.settings

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ParentalPinHasherTest {
    @Test
    fun hashesAndVerifiesSixToTwelveDigitPins() {
        val record = ParentalPinHasher.createRecord("246810")
        assertTrue(ParentalPinHasher.isHashedRecord(record))
        assertTrue(ParentalPinHasher.verify("246810", record))
        assertFalse(ParentalPinHasher.verify("246811", record))
        assertFalse(record.contains("246810"))
    }

    @Test
    fun rejectsShortPinsForNewRecords() {
        assertFalse(ParentalPinHasher.isValidNewPin("1234"))
        assertTrue(ParentalPinHasher.isValidExistingPin("1234"))
        assertTrue(ParentalPinHasher.isValidNewPin("123456"))
    }
}
