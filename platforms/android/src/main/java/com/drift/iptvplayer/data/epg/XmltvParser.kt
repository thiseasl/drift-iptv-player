package com.drift.iptvplayer.data.epg

import android.util.Xml
import com.drift.iptvplayer.data.db.ProgrammeEntity
import org.xmlpull.v1.XmlPullParser
import java.io.InputStream
import java.io.IOException
import java.util.TimeZone

/**
 * Minimal streaming XMLTV parser. Reads `<programme>` elements one at a time so we never
 * hold the whole document in memory — EPG feeds from big Xtream providers are routinely
 * 30-50 MB.
 *
 * XMLTV timestamps look like "20260420183000 +0200" or plain "20260420183000" (UTC). Only
 * the subset we actually need (title, desc, start/stop, channel) is parsed; everything
 * else is ignored.
 */
object XmltvParser {

    const val DEFAULT_MAX_PROGRAMMES = 250_000

    fun parse(
        input: InputStream,
        keepChannel: (String) -> Boolean = { true },
        maximumProgrammes: Int = DEFAULT_MAX_PROGRAMMES,
    ): List<ProgrammeEntity> {
        require(maximumProgrammes > 0) { "Maximum XMLTV programmes must be positive." }
        val programmes = mutableListOf<ProgrammeEntity>()
        val parser = Xml.newPullParser()
        parser.setFeature(XmlPullParser.FEATURE_PROCESS_NAMESPACES, false)
        // XMLTV feeds are untrusted provider input. Never process DTD declarations or entities.
        parser.setFeature(XmlPullParser.FEATURE_PROCESS_DOCDECL, false)
        parser.setInput(input, null)

        var event = parser.eventType
        while (event != XmlPullParser.END_DOCUMENT) {
            if (event == XmlPullParser.START_TAG && parser.name == "programme") {
                val channel = parser.getAttributeValue(null, "channel")
                if (channel != null && keepChannel(channel)) {
                    readProgramme(parser)?.let { programme ->
                        if (programmes.size >= maximumProgrammes) {
                            throw XmltvProgrammeLimitException(maximumProgrammes)
                        }
                        programmes.add(programme)
                    }
                } else {
                    skipElement(parser)
                }
            } else {
                // Fast-skip: don't descend into <channel> etc, we only need <programme>.
                event = parser.next()
                continue
            }
            event = parser.next()
        }
        return programmes
    }

    private fun readProgramme(parser: XmlPullParser): ProgrammeEntity? {
        // Always consume the complete programme element, even when its attributes are
        // invalid. Returning while positioned on START_TAG would let the outer parser
        // mistake nested markup inside this rejected entry for top-level XMLTV elements.
        val startAttr = parser.getAttributeValue(null, "start")
            ?: run { skipElement(parser); return null }
        val stopAttr = parser.getAttributeValue(null, "stop")
        val channel = parser.getAttributeValue(null, "channel")?.takeIf { it.isNotBlank() }
            ?: run { skipElement(parser); return null }

        val startMs = parseXmltvTime(startAttr)
            ?: run { skipElement(parser); return null }
        val stopMs = resolveStopTime(startMs, stopAttr)

        var title: String? = null
        var description: String? = null

        var depth = 1
        while (depth > 0) {
            when (parser.next()) {
                XmlPullParser.START_TAG -> {
                    depth++
                    when (parser.name) {
                        "title" -> readText(parser).also { depth-- }.let { if (title.isNullOrBlank()) title = it }
                        "desc" -> readText(parser).also { depth-- }.let { if (description.isNullOrBlank()) description = it }
                        else -> skipElement(parser).also { depth-- }
                    }
                }
                XmlPullParser.END_TAG -> depth--
                XmlPullParser.END_DOCUMENT -> depth = 0
            }
        }

        val safeTitle = title?.takeIf { it.isNotBlank() } ?: return null
        return ProgrammeEntity(
            channelKey = channel,
            startMs = startMs,
            stopMs = stopMs,
            title = safeTitle,
            description = description?.takeIf { it.isNotBlank() },
        )
    }

    private fun readText(parser: XmlPullParser): String {
        val sb = StringBuilder()
        var depth = 1
        while (depth > 0) {
            when (parser.next()) {
                XmlPullParser.TEXT -> if (depth == 1) sb.append(parser.text ?: "")
                XmlPullParser.START_TAG -> depth++
                XmlPullParser.END_TAG -> depth--
                XmlPullParser.END_DOCUMENT -> depth = 0
            }
        }
        return sb.toString().trim()
    }

    private fun skipElement(parser: XmlPullParser) {
        var depth = 1
        while (depth > 0) {
            when (parser.next()) {
                XmlPullParser.START_TAG -> depth++
                XmlPullParser.END_TAG -> depth--
                XmlPullParser.END_DOCUMENT -> return
            }
        }
    }

    /** Rejects inverted/zero-length programme windows and falls back to a safe duration. */
    internal fun resolveStopTime(startMs: Long, rawStop: String?): Long =
        rawStop?.let(::parseXmltvTime)
            ?.takeIf { it > startMs }
            ?: (startMs + DEFAULT_DURATION_MS)

    /**
     * Accepts "YYYYMMDDhhmm[ss]" (UTC) optionally followed by a "+0200"-style offset.
     * Returns epoch millis, or null if unparseable.
     */
    internal fun parseXmltvTime(raw: String): Long? {
        val match = XMLTV_TIMESTAMP.matchEntire(raw.trim()) ?: return null
        val timestamp = match.groupValues[1]
        val year = timestamp.substring(0, 4).toIntOrNull() ?: return null
        val month = timestamp.substring(4, 6).toIntOrNull() ?: return null
        val day = timestamp.substring(6, 8).toIntOrNull() ?: return null
        val hour = timestamp.substring(8, 10).toIntOrNull() ?: return null
        val minute = timestamp.substring(10, 12).toIntOrNull() ?: return null
        val second = if (timestamp.length == 14) {
            timestamp.substring(12, 14).toIntOrNull() ?: return null
        } else {
            0
        }

        val sign = when (match.groupValues[2]) {
            "+" -> 1
            "-" -> -1
            else -> 0
        }
        val offsetHours = match.groupValues[3].takeIf { it.isNotEmpty() }?.toIntOrNull() ?: 0
        val offsetMinutes = match.groupValues[4].takeIf { it.isNotEmpty() }?.toIntOrNull() ?: 0
        if (offsetHours !in 0..23 || offsetMinutes !in 0..59) return null
        val offsetTotalMinutes = sign * (offsetHours * 60 + offsetMinutes)

        val calendar = java.util.Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            isLenient = false
            clear()
            set(year, month - 1, day, hour, minute, second)
            set(java.util.Calendar.MILLISECOND, 0)
        }
        val localTimestampMs = runCatching { calendar.timeInMillis }.getOrNull() ?: return null
        return localTimestampMs - offsetTotalMinutes * 60_000L
    }

    private val XMLTV_TIMESTAMP = Regex("""^(\d{12}|\d{14})(?: ?([+-])(\d{2})(\d{2}))?$""")
    private const val DEFAULT_DURATION_MS = 30L * 60_000L
}

internal class XmltvProgrammeLimitException(limit: Int) :
    IOException("XMLTV feed exceeds the maximum of $limit programmes.")
