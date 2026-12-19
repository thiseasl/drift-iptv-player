package com.drift.iptvplayer.data.epg

import androidx.test.ext.junit.runners.AndroidJUnit4
import java.io.ByteArrayInputStream
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class XmltvParserInstrumentedTest {
    @Test
    fun malformedProgrammeSubtreeIsSkippedBeforeNextValidEntry() {
        val xml = """
            <tv>
              <programme channel="broken">
                <wrapper>
                  <programme channel="nested" start="20260420183000" stop="20260420190000">
                    <title>Must not be treated as a top-level programme</title>
                  </programme>
                </wrapper>
              </programme>
              <programme channel="valid" start="20260420193000" stop="20260420200000">
                <title>Valid programme</title>
              </programme>
            </tv>
        """.trimIndent()

        val parsed = XmltvParser.parse(ByteArrayInputStream(xml.toByteArray()))

        assertEquals(1, parsed.size)
        assertEquals("valid", parsed.single().channelKey)
        assertEquals("Valid programme", parsed.single().title)
    }

    @Test
    fun documentTypeEntitiesAreNotExpanded() {
        val xml = """
            <!DOCTYPE tv [<!ENTITY payload "expanded">]>
            <tv>
              <programme channel="test" start="20260420183000" stop="20260420190000">
                <title>&payload;</title>
              </programme>
            </tv>
        """.trimIndent()

        val result = runCatching {
            XmltvParser.parse(ByteArrayInputStream(xml.toByteArray()))
        }

        // A provider-controlled DTD must never inject expanded entity text into the EPG.
        assertEquals(false, result.getOrNull()?.any { it.title == "expanded" } ?: false)
    }

    @Test
    fun rejectsFeedsThatExceedTheConfiguredProgrammeLimit() {
        val xml = """
            <tv>
              <programme channel="one" start="20260420183000" stop="20260420190000"><title>One</title></programme>
              <programme channel="two" start="20260420193000" stop="20260420200000"><title>Two</title></programme>
            </tv>
        """.trimIndent()

        val failure = runCatching {
            XmltvParser.parse(ByteArrayInputStream(xml.toByteArray()), maximumProgrammes = 1)
        }.exceptionOrNull()

        assertEquals(true, failure is XmltvProgrammeLimitException)
    }

    @Test
    fun acceptsFeedsAtTheConfiguredProgrammeLimit() {
        val xml = """
            <tv>
              <programme channel="one" start="20260420183000" stop="20260420190000"><title>One</title></programme>
            </tv>
        """.trimIndent()

        val parsed = XmltvParser.parse(ByteArrayInputStream(xml.toByteArray()), maximumProgrammes = 1)

        assertEquals(1, parsed.size)
    }

}
