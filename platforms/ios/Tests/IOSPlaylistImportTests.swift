import DriftShared
import Foundation
import XCTest
@testable import DRIFT

private final class PlaylistStubURLProtocol: URLProtocol {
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

final class IOSPlaylistImportTests: XCTestCase {
    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PlaylistStubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    func testHTTPAndHTTPSPlaylistDownloadsSucceed() async throws {
        for scheme in ["http", "https"] {
            let session = makeSession()
            defer {
                PlaylistStubURLProtocol.handler = nil
                session.invalidateAndCancel()
            }
            PlaylistStubURLProtocol.handler = { request in
                let url = try XCTUnwrap(request.url)
                XCTAssertEqual(url.scheme, scheme)
                let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: nil))
                return (response, Data("#EXTM3U\n#EXTINF:-1,News\nhttps://stream.example/news.m3u8\n".utf8))
            }
            let url = try XCTUnwrap(URL(string: "\(scheme)://provider.example/list.m3u"))
            let result = try await BoundedPlaylistDownloader.download(from: url, session: session)
            defer { try? FileManager.default.removeItem(at: result.fileURL) }
            let text = try String(contentsOf: result.fileURL, encoding: .utf8)
            XCTAssertTrue(text.contains("#EXTM3U"))
        }
    }

    func testEmptyAndHTTPErrorPlaylistResponsesFail() async throws {
        let session = makeSession()
        defer {
            PlaylistStubURLProtocol.handler = nil
            session.invalidateAndCancel()
        }
        PlaylistStubURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil))
            return (response, Data())
        }
        let url = try XCTUnwrap(URL(string: "https://provider.example/missing.m3u8"))
        do {
            _ = try await BoundedPlaylistDownloader.download(from: url, session: session)
            XCTFail("HTTP 404 playlist responses must fail")
        } catch {
            XCTAssertEqual((error as? URLError)?.code, .badServerResponse)
        }
    }

    func testMalformedPlaylistTextParsesToNoChannels() {
        XCTAssertTrue(M3uParser.shared.parse(content: "not a playlist").isEmpty)
        XCTAssertTrue(M3uParser.shared.parse(content: "").isEmpty)
        XCTAssertTrue(M3uParser.shared.parse(content: "#EXTM3U\n#EXTINF:-1,Broken\n").isEmpty)
    }

    func testXtreamAcceptsHTTPAndHTTPSServerURLs() throws {
        XCTAssertNoThrow(try XtreamService(serverAddress: "http://provider.example:8080", username: "user", password: "pass"))
        XCTAssertNoThrow(try XtreamService(serverAddress: "https://provider.example", username: "user", password: "pass"))
    }
}
