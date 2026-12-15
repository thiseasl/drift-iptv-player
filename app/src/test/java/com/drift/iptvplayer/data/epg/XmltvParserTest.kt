package com.drift.iptvplayer.data.epg

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class XmltvParserTest {

    @Test
    fun `parses utc timestamps`() {
        assertEquals(1776709800000L, XmltvParser.parseXmltvTime("20260420183000"))
    }

    @Test
    fun `applies offsets with and without a space`() {
        val utc = XmltvParser.parseXmltvTime("20260420163000")
        assertEquals(utc, XmltvParser.parseXmltvTime("20260420183000 +0200"))
        assertEquals(utc, XmltvParser.parseXmltvTime("20260420183000+0200"))
    }

    @Test
    fun `accepts timestamps without seconds`() {
        assertEquals(
            XmltvParser.parseXmltvTime("20260420183000"),
            XmltvParser.parseXmltvTime("202604201830"),
        )
    }

    @Test
    fun `rejects garbage and malformed timestamp lengths`() {
        assertNull(XmltvParser.parseXmltvTime("2026"))
        assertNull(XmltvParser.parseXmltvTime("2026042018300"))
        assertNull(XmltvParser.parseXmltvTime("202604201830001"))
        assertNull(XmltvParser.parseXmltvTime("20260420183000 trailing"))
    }

    @Test
    fun `rejects invalid calendar values`() {
        assertNull(XmltvParser.parseXmltvTime("20261320183000"))
        assertNull(XmltvParser.parseXmltvTime("20260230183000"))
        assertNull(XmltvParser.parseXmltvTime("20260420243000"))
        assertNull(XmltvParser.parseXmltvTime("20260420186000"))
        assertNull(XmltvParser.parseXmltvTime("20260420183060"))
    }


    @Test
    fun `uses valid programme stop times and defaults invalid windows`() {
        val start = XmltvParser.parseXmltvTime("20260420183000")!!
        val later = XmltvParser.parseXmltvTime("20260420190000")!!

        assertEquals(later, XmltvParser.resolveStopTime(start, "20260420190000"))
        assertEquals(start + 30L * 60_000L, XmltvParser.resolveStopTime(start, null))
        assertEquals(start + 30L * 60_000L, XmltvParser.resolveStopTime(start, "20260420183000"))
        assertEquals(start + 30L * 60_000L, XmltvParser.resolveStopTime(start, "20260420180000"))
        assertEquals(start + 30L * 60_000L, XmltvParser.resolveStopTime(start, "invalid"))
    }

    @Test
    fun `rejects invalid timezone offsets`() {
        assertNull(XmltvParser.parseXmltvTime("20260420183000+2400"))
        assertNull(XmltvParser.parseXmltvTime("20260420183000+0160"))
        assertNull(XmltvParser.parseXmltvTime("20260420183000-1260"))
    }
}
