import XCTest
@testable import DRIFTmacOSCore

final class MacXtreamServiceTests: XCTestCase {
    func testRejectsCredentialsEmbeddedInServerURL() {
        XCTAssertThrowsError(try MacXtreamService(
            serverAddress: "https://user:pass@example.com",
            username: "user",
            password: "pass"
        ))
    }

    func testRejectsNonHTTPServerURL() {
        XCTAssertThrowsError(try MacXtreamService(
            serverAddress: "file:///tmp/provider",
            username: "user",
            password: "pass"
        ))
    }

    func testAcceptsHTTPXtreamServerURL() throws {
        XCTAssertNoThrow(try MacXtreamService(
            serverAddress: "http://provider.example:8080",
            username: "user",
            password: "pass"
        ))
    }

    func testAcceptsHTTPSXtreamServerURL() throws {
        XCTAssertNoThrow(try MacXtreamService(
            serverAddress: "https://provider.example",
            username: "user",
            password: "pass"
        ))
    }

    func testEmptyAndMalformedLiveCataloguesFailCleanly() async throws {
        let (service, session) = try makeService()
        defer {
            XtreamStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }
        XtreamStubURLProtocol.handler = { request in
            let query = try self.query(request)
            if query["action"] == nil {
                return try self.response(for: request, json: #"{"user_info":{"auth":"1"}}"#)
            }
            if query["action"] == "get_live_categories" {
                return try self.response(for: request, json: "[]")
            }
            return try self.response(for: request, json: "[]")
        }
        do {
            _ = try await service.loadLiveCatalogue()
            XCTFail("An empty live catalogue must be reported.")
        } catch let error as MacXtreamError {
            XCTAssertEqual(error, .emptyCatalogue)
        }

        XtreamStubURLProtocol.handler = { request in
            try self.response(for: request, json: "not-json")
        }
        do {
            _ = try await service.loadLiveCatalogue()
            XCTFail("A malformed Xtream response must be reported.")
        } catch {
            XCTAssertTrue(error is MacXtreamError || error is DecodingError || (error as NSError).domain == NSCocoaErrorDomain)
        }
    }

    func testRequiresCredentials() {
        XCTAssertThrowsError(try MacXtreamService(
            serverAddress: "https://provider.example",
            username: " ",
            password: ""
        ))
    }

    func testRejectsCredentialsThatCouldEscapeTheStreamPath() {
        XCTAssertThrowsError(try MacXtreamService(
            serverAddress: "https://provider.example",
            username: "user/../admin",
            password: "pass"
        )) { error in
            XCTAssertEqual(error as? MacXtreamError, .invalidCredentials)
        }
    }

    func testMoviesSeriesAndEpisodesMapProviderResponses() async throws {
        let (service, session) = try makeService()
        defer {
            XtreamStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }
        XtreamStubURLProtocol.handler = { request in
            let query = try self.query(request)
            switch query["action"] {
            case "get_vod_categories":
                return try self.response(for: request, json: #"[{"category_id":"3","category_name":"Action"}]"#)
            case "get_vod_streams":
                return try self.response(for: request, json: #"[{"stream_id":9,"name":"Night Run","category_id":"3","container_extension":"mkv"}]"#)
            case "get_series_categories":
                return try self.response(for: request, json: #"[{"category_id":"4","category_name":"Drama"}]"#)
            case "get_series":
                return try self.response(for: request, json: #"[{"series_id":"900","name":"North","category_id":"4"}]"#)
            case "get_series_info":
                XCTAssertEqual(query["series_id"], "900")
                return try self.response(for: request, json: #"{"episodes":{"2":[{"id":"22","title":"Later","container_extension":"../mkv","episode_num":1}],"1":[{"id":"11","title":"Earlier","container_extension":"mp4","episode_num":2}]}}"#)
            default:
                throw URLError(.badURL)
            }
        }

        let movies = try await service.loadVodCatalogue()
        XCTAssertEqual(movies.map(\.name), ["Night Run"])
        XCTAssertEqual(movies.first?.group, "Action")
        XCTAssertEqual(movies.first?.streamURL.path, "/movie/test-user/test-password/9.mkv")

        let series = try await service.loadSeriesCatalogue()
        XCTAssertEqual(series.map(\.id), ["900"])
        let episodes = try await service.loadEpisodes(seriesID: "900")
        XCTAssertEqual(episodes.map(\.id), ["11", "22"])
        XCTAssertEqual(episodes.first?.streamURL.path, "/series/test-user/test-password/11.mp4")
        XCTAssertEqual(episodes.last?.streamURL.path, "/series/test-user/test-password/22.mp4")
    }

    func testMalformedEpisodePayloadAndProgrammeLimitFailSafely() async throws {
        let (service, session) = try makeService()
        defer {
            XtreamStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }
        XtreamStubURLProtocol.handler = { request in
            try self.response(for: request, json: #"{"episodes":[]}"#)
        }
        do {
            _ = try await service.loadEpisodes(seriesID: "900")
            XCTFail("An empty episode list must be reported.")
        } catch let error as MacXtreamError {
            XCTAssertEqual(error, .emptyEpisodes)
        }

        let xml = """
        <tv>
          <programme channel="news" start="20261215110000 +0000" stop="20261215113000 +0000"><title>One</title><desc>First</desc></programme>
          <programme channel="news" start="20261215113000 +0000" stop="20261215120000 +0000"><title>Two</title></programme>
        </tv>
        """
        XCTAssertThrowsError(try MacXtreamService.parseXMLTV(Data(xml.utf8), channelIDs: ["news"], maximumProgrammes: 1)) { error in
            XCTAssertEqual(error as? MacXtreamError, .programmeLimitExceeded)
        }
        let parsed = try MacXtreamService.parseXMLTV(Data(xml.utf8), channelIDs: ["news"], maximumProgrammes: 2)
        XCTAssertEqual(parsed["news"]?.map(\.title), ["One", "Two"])
        XCTAssertEqual(parsed["news"]?.first?.summary, "First")
    }

    private func makeService() throws -> (MacXtreamService, URLSession) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [XtreamStubURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let service = try MacXtreamService(
            serverAddress: "https://provider.example",
            username: "test-user",
            password: "test-password",
            session: session
        )
        return (service, session)
    }

    private func query(_ request: URLRequest) throws -> [String: String] {
        let components = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)
        return Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    }

    private func response(for request: URLRequest, status: Int = 200, json: String) throws -> (HTTPURLResponse, Data) {
        let url = try XCTUnwrap(request.url)
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]))
        return (response, Data(json.utf8))
    }
}

private final class XtreamStubURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
