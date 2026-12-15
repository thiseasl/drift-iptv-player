import Foundation
import XCTest
@testable import DRIFT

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

final class IOSXtreamServiceTests: XCTestCase {
    private func makeService() throws -> (XtreamService, URLSession) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [XtreamStubURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let service = try XtreamService(
            serverAddress: "https://provider.example",
            username: "test-user",
            password: "test-password",
            session: session
        )
        return (service, session)
    }

    private func response(for request: URLRequest, status: Int = 200, json: String) throws -> (HTTPURLResponse, Data) {
        let url = try XCTUnwrap(request.url)
        let response = try XCTUnwrap(HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        ))
        return (response, Data(json.utf8))
    }

    func testServerAddressRejectsEmbeddedCredentialsQueryAndFragment() {
        for address in [
            "https://user:pass@provider.example",
            "https://provider.example?token=secret",
            "https://provider.example#fragment"
        ] {
            XCTAssertThrowsError(
                try XtreamService(serverAddress: address, username: "user", password: "pass"),
                "Expected invalid Xtream server address to be rejected: \\(address)"
            ) { error in
                guard let serviceError = error as? XtreamServiceError,
                      case .invalidServer = serviceError else {
                    XCTFail("Expected invalidServer, received \\(error)")
                    return
                }
            }
        }
    }

    func testLiveCatalogueMapsProviderCategoriesAndEPGIdentifiers() async throws {
        let (service, session) = try makeService()
        defer {
            XtreamStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }

        XtreamStubURLProtocol.handler = { request in
            let components = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)
            let query = Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            XCTAssertEqual(query["username"], "test-user")
            XCTAssertEqual(query["password"], "test-password")

            switch query["action"] {
            case nil:
                return try self.response(for: request, json: #"{"user_info":{"auth":"1"}}"#)
            case "get_live_categories":
                return try self.response(for: request, json: #"[{"category_id":"7","category_name":"News"}]"#)
            case "get_live_streams":
                return try self.response(for: request, json: #"[{"stream_id":42,"name":"News HD","category_id":"7","epg_channel_id":"news.hd"}]"#)
            default:
                throw URLError(.badURL)
            }
        }

        let channels = try await service.loadLiveCatalogue()
        XCTAssertEqual(channels.count, 1)
        XCTAssertEqual(channels.first?.id, "42")
        XCTAssertEqual(channels.first?.name, "News HD")
        XCTAssertEqual(channels.first?.groupTitle, "News")
        XCTAssertEqual(channels.first?.epgChannelId, "news.hd")
        XCTAssertEqual(channels.first?.streamURL.path, "/live/test-user/test-password/42.ts")
    }

    func testSeriesEpisodesAreSortedBySeasonAndEpisodeNumber() async throws {
        let (service, session) = try makeService()
        defer {
            XtreamStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }

        XtreamStubURLProtocol.handler = { request in
            let components = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)
            let query = Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            XCTAssertEqual(query["action"], "get_series_info")
            XCTAssertEqual(query["series_id"], "900")
            return try self.response(
                for: request,
                json: #"{"episodes":{"2":[{"id":"22","title":"Season 2","container_extension":"mkv","episode_num":1}],"1":[{"id":"11","title":"Season 1","container_extension":"mp4","episode_num":1}]}}"#
            )
        }

        let episodes = try await service.loadEpisodes(seriesID: "900")
        XCTAssertEqual(episodes.map(\.id), ["11", "22"])
        XCTAssertEqual(episodes.map(\.season), ["1", "2"])
        XCTAssertEqual(episodes.first?.streamURL.path, "/series/test-user/test-password/11.mp4")
        XCTAssertEqual(episodes.last?.streamURL.path, "/series/test-user/test-password/22.mkv")
    }

    func testUnauthenticatedAccountIsRejected() async throws {
        let (service, session) = try makeService()
        defer {
            XtreamStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }

        XtreamStubURLProtocol.handler = { request in
            try self.response(for: request, json: #"{"user_info":{"auth":0}}"#)
        }

        do {
            _ = try await service.loadLiveCatalogue()
            XCTFail("An unauthenticated provider account must be rejected.")
        } catch let error as XtreamServiceError {
            if case .unauthorized = error {
                // Expected.
            } else {
                XCTFail("Expected unauthorized, received \(error).")
            }
        }
    }

    func testNonSuccessfulHTTPResponseIsRejected() async throws {
        let (service, session) = try makeService()
        defer {
            XtreamStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }

        XtreamStubURLProtocol.handler = { request in
            try self.response(for: request, status: 503, json: #"{"error":"unavailable"}"#)
        }

        do {
            _ = try await service.loadLiveCatalogue()
            XCTFail("A non-successful HTTP response must be rejected.")
        } catch let error as XtreamServiceError {
            if case .invalidResponse = error {
                // Expected.
            } else {
                XCTFail("Expected invalidResponse, received \(error).")
            }
        }
    }
}
