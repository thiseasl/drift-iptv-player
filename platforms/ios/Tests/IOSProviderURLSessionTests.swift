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

}
