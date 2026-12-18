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

    func testRequiresCredentials() {
        XCTAssertThrowsError(try MacXtreamService(
            serverAddress: "https://provider.example",
            username: " ",
            password: ""
        ))
    }
}
