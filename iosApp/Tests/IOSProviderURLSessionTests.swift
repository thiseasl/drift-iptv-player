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
}
