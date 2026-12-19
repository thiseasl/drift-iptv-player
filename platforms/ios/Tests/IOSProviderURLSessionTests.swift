import Foundation
import XCTest
@testable import DRIFT

final class IOSProviderURLSessionTests: XCTestCase {
    func testProviderSessionDoesNotPersistResponsesAndUsesBoundedTimeouts() {
        let configuration = ProviderURLSession.shared.configuration

        XCTAssertNil(configuration.urlCache)
        XCTAssertEqual(configuration.requestCachePolicy, .reloadIgnoringLocalCacheData)
        XCTAssertEqual(configuration.timeoutIntervalForRequest, 15)
        XCTAssertEqual(configuration.timeoutIntervalForResource, 120)
    }
    func testProviderURLValidatorAcceptsValidHTTPAndHTTPSEndpoints() {
        XCTAssertNotNil(ProviderURLValidator.httpURL("https://provider.example/list.m3u?token=abc"))
        XCTAssertNotNil(ProviderURLValidator.httpURL("http://provider.example:8080/get.php"))
    }

    func testProviderURLValidatorRejectsInvalidSchemesHostsAndPorts() {
        XCTAssertNil(ProviderURLValidator.httpURL("file:///tmp/list.m3u"))
        XCTAssertNil(ProviderURLValidator.httpURL("https:///list.m3u"))
        XCTAssertNil(ProviderURLValidator.httpURL("https://provider.example:0/list.m3u"))
        XCTAssertNil(ProviderURLValidator.httpURL("https://provider.example:65536/list.m3u"))
        XCTAssertNil(ProviderURLValidator.httpURL("https://user:pass@provider.example/list.m3u"))
    }

    func testXtreamServerURLRejectsQueryAndFragment() {
        XCTAssertNotNil(ProviderURLValidator.httpURL("https://provider.example:8443", allowQuery: false))
        XCTAssertNil(ProviderURLValidator.httpURL("https://provider.example?token=secret", allowQuery: false))
        XCTAssertNil(ProviderURLValidator.httpURL("https://provider.example#fragment", allowQuery: false))
    }

    func testXtreamServiceRejectsMalformedServerBeforeNetworkAccess() {
        for address in [
            "ftp://provider.example",
            "https://provider.example:0",
            "https://provider.example:65536",
            "https://user:pass@provider.example",
            "https://provider.example?token=secret",
            "https://provider.example#fragment"
        ] {
            XCTAssertThrowsError(
                try XtreamService(serverAddress: address, username: "user", password: "pass"),
                "Expected invalid Xtream server to be rejected: \(address)"
            ) { error in
                XCTAssertEqual((error as? XtreamServiceError)?.errorDescription, XtreamServiceError.invalidServer.errorDescription)
            }
        }
    }

    func testXtreamServiceAcceptsValidServerWithoutMakingNetworkRequest() throws {
        let service = try XtreamService(
            serverAddress: "https://provider.example:8443/",
            username: " user ",
            password: "pass"
        )
        XCTAssertEqual(service.server.host, "provider.example")
        XCTAssertEqual(service.server.port, 8443)
        XCTAssertEqual(service.username, "user")
    }

}
