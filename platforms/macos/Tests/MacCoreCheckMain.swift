import Foundation
import DRIFTmacOSCore

@main
struct MacCoreCheckMain {
    static func main() {
        checkPlaylist()
        checkXtreamSync()
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            do {
                try await checkXtreamNetwork()
                print("macOS core checks passed")
                semaphore.signal()
            } catch {
                fputs("macOS core checks failed: \(error)\n", stderr)
                exit(1)
            }
        }
        semaphore.wait()
    }

    static func checkPlaylist() {
        let playlist = """
        #EXTM3U url-tvg="https://guide.example/xmltv.xml"
        #EXTINF:-1 tvg-id="news.hd" tvg-name="News Guide" tvg-language="English" tvg-country="NL" tvg-url="https://guide.example/xmltv.xml" tvg-logo="https://cdn.example/news.png" group-title="News, Sports",News HD
        https://stream.example/live/news.m3u8
        #EXTINF:-1,Movie Night
        https://stream.example/movie/1.mp4
        #EXTINF:-1,Episode One
        #EXTGRP:Drama
        https://stream.example/series/1.mkv
        """
        let parsed = try! MacPlaylistParser.parse(playlist)
        precondition(parsed.epgURL?.absoluteString == "https://guide.example/xmltv.xml")
        precondition(parsed.entries.map(\.name) == ["News HD", "Movie Night", "Episode One"])
        precondition(parsed.entries.map(\.group) == ["News, Sports", "", "Drama"])
        precondition(parsed.entries.map(\.kind) == [.live, .movie, .episode])
        precondition(parsed.entries[0].id == "news.hd")
        precondition(parsed.entries[0].metadata["tvg-name"] == "News Guide")
        precondition(parsed.entries[0].metadata["tvg-language"] == "English")
        precondition(parsed.entries[0].metadata["tvg-country"] == "NL")
        precondition(parsed.entries[0].metadata["tvg-url"] == "https://guide.example/xmltv.xml")

        let alternateAttributes = """
        #EXTM3U url-tvg='https://guide.example/alternate.xml'
        #EXTINF:-1 tvg-name='Cinema Guide' tvg-language=French tvg-country='FR' group-title='Films, Classics',Cinema
        https://stream.example/live/cinema.m3u8
        """
        let alternateParsed = try! MacPlaylistParser.parse(alternateAttributes)
        precondition(alternateParsed.epgURL?.absoluteString == "https://guide.example/alternate.xml")
        precondition(alternateParsed.entries[0].metadata["tvg-name"] == "Cinema Guide")
        precondition(alternateParsed.entries[0].metadata["tvg-language"] == "French")
        precondition(alternateParsed.entries[0].metadata["tvg-country"] == "FR")
        precondition(alternateParsed.entries[0].group == "Films, Classics")

        let nameFallback = """
        #EXTM3U
        #EXTINF:-1 tvg-name=Fallback
        https://stream.example/live/fallback.m3u8
        """
        let fallbackParsed = try! MacPlaylistParser.parse(nameFallback)
        precondition(fallbackParsed.entries[0].name == "Fallback")

        let skipped = """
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
        let filtered = try! MacPlaylistParser.parse(skipped)
        precondition(filtered.entries.map(\.name) == ["Kept", "Also kept"])
        precondition(filtered.entries.map(\.id) == ["news", "news#2"])
        precondition(filtered.skippedInvalid == 2 && filtered.skippedDuplicates == 1)
        precondition((try? MacPlaylistParser.parse("https://stream.example/a")) == nil)
        precondition((try? MacPlaylistParser.parse("#EXTM3U\n#EXTINF:-1,Only\nhttps://stream.example/a\n#EXTINF:-1,Extra\nhttps://stream.example/b\n", maximumEntries: 1)) == nil)
    }

    static func checkXtreamSync() {
        precondition((try? MacXtreamService(serverAddress: "https://user:pass@example.com", username: "user", password: "pass")) == nil)
        precondition((try? MacXtreamService(serverAddress: "https://provider.example:0", username: "user", password: "pass")) == nil)
        precondition((try? MacXtreamService(serverAddress: "https://provider.example:65536", username: "user", password: "pass")) == nil)
        precondition((try? MacXtreamService(serverAddress: "https://provider.example", username: "user/../admin", password: "pass")) == nil)
        let xml = """
        <tv>
          <programme channel="news" start="20261215110000 +0000" stop="20261215113000 +0000"><title>One</title><desc>First</desc></programme>
          <programme channel="news" start="20261215113000 +0000" stop="20261215120000 +0000"><title>Two</title></programme>
        </tv>
        """
        precondition((try? MacXtreamService.parseXMLTV(Data(xml.utf8), channelIDs: ["news"], maximumProgrammes: 1)) == nil)
        let parsed = try! MacXtreamService.parseXMLTV(Data(xml.utf8), channelIDs: ["news"], maximumProgrammes: 2)
        precondition(parsed["news"]?.map(\.title) == ["One", "Two"])
        precondition(parsed["news"]?.first?.summary == "First")
    }

    static func checkXtreamNetwork() async throws {
        final class Stub: URLProtocol {
            static var payload: Data = Data()
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func startLoading() {
                let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Self.payload)
                client?.urlProtocolDidFinishLoading(self)
            }
            override func stopLoading() {}
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Stub.self]
        let session = URLSession(configuration: configuration)
        let service = try MacXtreamService(serverAddress: "https://provider.example", username: "test-user", password: "test-password", session: session)
        Stub.payload = Data(#"[{"category_id":"3","category_name":"Action"}]"#.utf8)
        // The service issues two requests. Swap payloads by URL action.
        final class Router: URLProtocol {
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func startLoading() {
                let action = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "action" }?.value
                let json: String
                switch action {
                case "get_vod_categories": json = #"[{"category_id":"3","category_name":"Action"}]"#
                case "get_vod_streams": json = #"[{"stream_id":9,"name":"Night Run","category_id":"3","container_extension":"mkv"}]"#
                case "get_series_categories": json = #"[{"category_id":"4","category_name":"Drama"}]"#
                case "get_series": json = #"[{"series_id":"900","name":"North","category_id":"4"}]"#
                case "get_series_info": json = #"{"episodes":{"2":[{"id":"22","title":"Later","container_extension":"../mkv","episode_num":1}],"1":[{"id":"11","title":"Earlier","container_extension":"mp4","episode_num":2}]}}"#
                default: json = "{}"
                }
                let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data(json.utf8))
                client?.urlProtocolDidFinishLoading(self)
            }
            override func stopLoading() {}
        }
        let routed = URLSessionConfiguration.ephemeral
        routed.protocolClasses = [Router.self]
        let routedSession = URLSession(configuration: routed)
        let routedService = try MacXtreamService(serverAddress: "https://provider.example", username: "test-user", password: "test-password", session: routedSession)
        let movies = try await routedService.loadVodCatalogue()
        precondition(movies.first?.name == "Night Run")
        precondition(movies.first?.group == "Action")
        precondition(movies.first?.streamURL.path == "/movie/test-user/test-password/9.mkv")
        let episodes = try await routedService.loadEpisodes(seriesID: "900")
        precondition(episodes.map(\.id) == ["11", "22"])
        precondition(episodes.last?.streamURL.path == "/series/test-user/test-password/22.mp4")
        _ = service
        session.invalidateAndCancel()
        routedSession.invalidateAndCancel()
    }
}
