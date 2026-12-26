package com.drift.iptvplayer.data.m3u

import com.drift.iptvplayer.data.ContentType
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class M3uParserCommonTest {

    @Test
    fun parsesAttributesAndStreamUrl() {
        val channel = M3uParser.parse(
            """#EXTM3U
                |#EXTINF:-1 tvg-id="npo1.nl" tvg-logo="https://logo/npo1.png" group-title="Nederland",NPO 1
                |https://stream/npo1.ts
            """.trimMargin(),
        ).single()

        assertEquals("npo1.nl", channel.id)
        assertEquals("NPO 1", channel.name)
        assertEquals("https://logo/npo1.png", channel.logoUrl)
        assertEquals("Nederland", channel.groupTitle)
        assertEquals("https://stream/npo1.ts", channel.streamUrl)
        assertEquals("npo1.nl", channel.epgChannelId)
        assertEquals(ContentType.TV, channel.type)
    }

    @Test
    fun supportsCommaInsideQuotedAttributes() {
        val channel = M3uParser.parse(
            """#EXTINF:-1 tvg-id="news" group-title="News, Sports",Channel One
                |https://example.test/1
            """.trimMargin(),
        ).single()

        assertEquals("Channel One", channel.name)
        assertEquals("News, Sports", channel.groupTitle)
    }

    @Test
    fun supportsExtgrpFallback() {
        val channel = M3uParser.parse(
            "#EXTINF:-1,Foo\n#EXTGRP:Kids\nhttps://example.test/foo",
        ).single()

        assertEquals("Kids", channel.groupTitle)
    }

    @Test
    fun duplicateTvgIdsRemainUnique() {
        val channels = M3uParser.parse(
            "#EXTINF:-1 tvg-id=\"same\",HD\nhttps://x/hd\n" +
                "#EXTINF:-1 tvg-id=\"same\",SD\nhttps://x/sd",
        )

        assertEquals(listOf("same", "same#2"), channels.map { it.id })
    }

    @Test
    fun idsDoNotDependOnPlaylistPosition() {
        val first = M3uParser.parse("#EXTINF:-1,Foo\nhttps://x/foo").single().id
        val second = M3uParser.parse(
            "#EXTINF:-1,Other\nhttps://x/other\n#EXTINF:-1,Foo\nhttps://x/foo",
        )[1].id

        assertEquals(first, second)
    }

    @Test
    fun fallbackIdsPreserveExistingJavaHashEncoding() {
        val channel = M3uParser.parse("#EXTINF:-1,Foo\nhttps://x/foo").single()
        assertEquals("foo#ea68ad40", channel.id)
    }

    @Test
    fun fallbackIdsMatchJavaHashForSupplementaryUnicodeCharacters() {
        val channel = M3uParser.parse("#EXTINF:-1,💡\nhttps://x/💡").single()
        assertEquals("💡#2070f44a", channel.id)
    }

    @Test
    fun fallbackIdsUseUnsignedHexForNegativeJavaHashes() {
        // "polygenelubricants" has Java String.hashCode() == 0x80000000.
        val channel = M3uParser.parse("#EXTINF:-1,Foo\npolygenelubricants").single()
        assertEquals("foo#80000000", channel.id)
    }

    @Test
    fun urlClassificationMatchesCurrentAndroidBehaviour() {
        val channels = M3uParser.parse(
            "#EXTINF:-1,Film\nhttps://x/movie/u/p/1.mp4\n" +
                "#EXTINF:-1,Live\nhttps://x/live/u/p/2.ts",
        )

        assertEquals(listOf(ContentType.MOVIE, ContentType.TV), channels.map { it.type })
    }

    @Test
    fun classifiesXtreamSeriesUrlsSeparatelyFromLiveAndMovies() {
        val channels = M3uParser.parse(
            "#EXTINF:-1,Film\nhttps://provider.test/movie/user/pass/1.mp4?token=abc\n" +
                "#EXTINF:-1,Episode\nhttps://provider.test/series/user/pass/2.mkv\n" +
                "#EXTINF:-1,Live\nhttps://provider.test/live/user/pass/3.ts",
        )

        assertEquals(
            listOf(ContentType.MOVIE, ContentType.SERIES, ContentType.TV),
            channels.map { it.type },
        )
    }

    @Test
    fun emptyAndOrphanEntriesAreIgnored() {
        assertEquals(0, M3uParser.parse("").size)
        assertEquals(0, M3uParser.parse("#EXTM3U\n").size)
        assertEquals(
            listOf("Valid"),
            M3uParser.parse("#EXTINF:-1,Orphan\n#EXTINF:-1,Valid\nhttps://x/valid")
                .map { it.name },
        )
    }

    @Test
    fun explicitIdsCannotCollideWithDuplicateIdSuffixes() {
        val channels = M3uParser.parse(
            "#EXTINF:-1 tvg-id=\"news\",News HD\nhttps://x/hd\n" +
                "#EXTINF:-1 tvg-id=\"news\",News SD\nhttps://x/sd\n" +
                "#EXTINF:-1 tvg-id=\"news#2\",News Extra\nhttps://x/extra",
        )

        assertEquals(listOf("news", "news#2", "news#2#2"), channels.map { it.id })
    }

    @Test
    fun explicitIdsCannotCollideWithGeneratedFallbackIds() {
        val channels = M3uParser.parse(
            "#EXTINF:-1 tvg-id=\"foo#ea68ad40\",Explicit\nhttps://x/explicit\n" +
                "#EXTINF:-1,Foo\nhttps://x/foo",
        )

        assertEquals(listOf("foo#ea68ad40", "foo#ea68ad40#2"), channels.map { it.id })
    }

    @Test
    fun absentOptionalAttributesRemainNull() {
        val channel = M3uParser.parse("#EXTINF:-1,Plain\nhttps://x/plain").single()
        assertNull(channel.logoUrl)
        assertNull(channel.groupTitle)
        assertNull(channel.epgChannelId)
    }

    @Test
    fun ignoresUrlsWithoutAnExtendedInfoEntryAndCommentsBetweenEntryAndUrl() {
        val channels = M3uParser.parse(
            """#EXTM3U
                |https://example.test/orphan.ts
                |#EXTVLCOPT:http-user-agent=DRIFT
                |#EXTINF:-1,Valid channel
                |#EXTVLCOPT:network-caching=1000
                |https://example.test/valid.ts
            """.trimMargin(),
        )

        assertEquals(listOf("Valid channel"), channels.map { it.name })
        assertEquals(listOf("https://example.test/valid.ts"), channels.map { it.streamUrl })
    }

    @Test
    fun extgrpDoesNotLeakIntoFollowingEntries() {
        val channels = M3uParser.parse(
            """#EXTM3U
                |#EXTINF:-1,Grouped
                |#EXTGRP:Kids
                |https://example.test/kids.ts
                |#EXTINF:-1,Ungrouped
                |https://example.test/general.ts
            """.trimMargin(),
        )

        assertEquals(listOf("Kids", null), channels.map { it.groupTitle })
    }

    @Test
    fun toleratesCrLfAndWhitespaceAroundStreamLines() {
        val channels = M3uParser.parse(
            "#EXTM3U\r\n#EXTINF:-1,  Channel  \r\n  https://example.test/live.ts  \r\n",
        )

        assertEquals(1, channels.size)
        assertEquals("Channel", channels.single().name)
        assertEquals("https://example.test/live.ts", channels.single().streamUrl)
    }

    @Test
    fun ignoresIncompleteTrailingEntry() {
        val channels = M3uParser.parse(
            "#EXTM3U\n#EXTINF:-1,No stream\n",
        )

        assertEquals(0, channels.size)
    }

    @Test
    fun rejectsPlaylistsThatExceedTheConfiguredEntryLimit() {
        val content = "#EXTINF:-1,One\nhttps://example.test/1\n" +
            "#EXTINF:-1,Two\nhttps://example.test/2"

        val failure = runCatching {
            M3uParser.parse(content.lineSequence(), maximumEntries = 1)
        }.exceptionOrNull()

        assertEquals(
            "Playlist exceeds the maximum of 1 entries.",
            failure?.message,
        )
    }

    @Test
    fun acceptsPlaylistsAtTheConfiguredEntryLimit() {
        val content = "#EXTINF:-1,One\nhttps://example.test/1\n" +
            "#EXTINF:-1,Two\nhttps://example.test/2"

        assertEquals(2, M3uParser.parse(content.lineSequence(), maximumEntries = 2).size)
    }

    @Test
    fun emptyAndMalformedPlaylistsProduceNoChannels() {
        assertEquals(0, M3uParser.parse("").size)
        assertEquals(0, M3uParser.parse("not a playlist").size)
        assertEquals(0, M3uParser.parse("#EXTM3U\n#EXTINF:-1,Broken").size)
    }

}
