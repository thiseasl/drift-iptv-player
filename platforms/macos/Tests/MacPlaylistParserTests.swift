import XCTest
@testable import DRIFTmacOSCore

final class MacPlaylistParserTests: XCTestCase {
    func testParsesAttributesLogosEPGIdentifiersAndHeaderGuide() throws {
        let playlist = """
        #EXTM3U url-tvg="https://guide.example/xmltv.xml"
        #EXTINF:-1 tvg-id="news.hd" tvg-logo="https://cdn.example/news.png" group-title="News, Sports",News HD
        https://stream.example/live/news.m3u8
        #EXTINF:-1,Movie Night
        https://stream.example/movie/1.mp4
        #EXTINF:-1,Episode One
        #EXTGRP:Drama
        https://stream.example/series/1.mkv
        """

        let parsed = try MacPlaylistParser.parse(playlist)
        XCTAssertEqual(parsed.epgURL?.absoluteString, "https://guide.example/xmltv.xml")
        XCTAssertEqual(parsed.entries.map(\.name), ["News HD", "Movie Night", "Episode One"])
        XCTAssertEqual(parsed.entries.map(\.group), ["News, Sports", "", "Drama"])
        XCTAssertEqual(parsed.entries.map(\.kind), [.live, .movie, .episode])
        XCTAssertEqual(parsed.entries[0].id, "news.hd")
        XCTAssertEqual(parsed.entries[0].epgChannelID, "news.hd")
        XCTAssertEqual(parsed.entries[0].logoURL?.absoluteString, "https://cdn.example/news.png")
    }

    func testSkipsInvalidAndDuplicateStreamsAndSuffixesRepeatedEPGIDs() throws {
        let playlist = """
        #EXTM3U
        #EXTINF:-1 tvg-id="news",First
        https://user:secret@stream.example/a
        #EXTINF:-1 tvg-id="news",Second
        javascript:alert(1)
        #EXTINF:-1 tvg-id="news",Kept
        https://stream.example/channel
        #EXTINF:-1 tvg-id="news",Duplicate
        https://stream.example/channel
        #EXTINF:-1 tvg-id="news",Also kept
        https://stream.example/other
        """

        let parsed = try MacPlaylistParser.parse(playlist)
        XCTAssertEqual(parsed.entries.map(\.name), ["Kept", "Also kept"])
        XCTAssertEqual(parsed.entries.map(\.id), ["news", "news#2"])
        XCTAssertEqual(parsed.skippedInvalid, 2)
        XCTAssertEqual(parsed.skippedDuplicates, 1)
    }

    func testRejectsPlaylistsThatAreNotM3UOrExceedTheEntryLimit() {
        XCTAssertThrowsError(try MacPlaylistParser.parse("https://stream.example/a")) { error in
            XCTAssertEqual(error as? MacPlaylistError, .invalidPlaylist)
        }
        XCTAssertThrowsError(try MacPlaylistParser.parse("#EXTM3U\n#EXTINF:-1,Only\nhttps://stream.example/a\n#EXTINF:-1,Extra\nhttps://stream.example/b\n", maximumEntries: 1)) { error in
            XCTAssertEqual(error as? MacPlaylistError, .tooManyEntries(1))
        }
    }

    func testAcceptsHTTPAndHTTPSPlaylistStreams() throws {
        let playlist = """
        #EXTM3U url-tvg="http://guide.example/xmltv.xml"
        #EXTINF:-1 tvg-id="http.news",HTTP News
        http://stream.example/live/news.m3u8
        #EXTINF:-1,HTTPS Movie
        https://stream.example/movie/1.mp4
        """
        let parsed = try MacPlaylistParser.parse(playlist)
        XCTAssertEqual(parsed.epgURL?.scheme, "http")
        XCTAssertEqual(parsed.entries.map(\.streamURL.scheme), ["http", "https"])
        XCTAssertEqual(parsed.entries.map(\.kind), [.live, .movie])
    }

    func testEmptyAndFullyInvalidPlaylistsFailCleanly() {
        XCTAssertThrowsError(try MacPlaylistParser.parse("#EXTM3U\n")) { error in
            XCTAssertEqual(error as? MacPlaylistError, .emptyPlaylist)
        }
        XCTAssertThrowsError(try MacPlaylistParser.parse("#EXTM3U\n#EXTINF:-1,Bad\nnot a url\n")) { error in
            XCTAssertEqual(error as? MacPlaylistError, .emptyPlaylist)
        }
    }
}
