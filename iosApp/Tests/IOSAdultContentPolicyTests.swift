import XCTest
@testable import DRIFT

final class IOSAdultContentPolicyTests: XCTestCase {
    func testDetectsAdultLabelsInTitlesAndCategories() {
        XCTAssertTrue(IOSAdultContentPolicy.isAdultContent(title: "Adult Premium", category: "Entertainment"))
        XCTAssertTrue(IOSAdultContentPolicy.isAdultContent(title: "Late Night", category: "XXX"))
        XCTAssertTrue(IOSAdultContentPolicy.isAdultContent(title: "Erotic Collection", category: "Movies"))
        XCTAssertTrue(IOSAdultContentPolicy.isAdultContent(title: "Premium 18+", category: nil))
    }

    func testClassificationIsCaseAndDiacriticInsensitive() {
        XCTAssertTrue(IOSAdultContentPolicy.isAdultContent(title: "PÖRN Channel", category: nil))
        XCTAssertTrue(IOSAdultContentPolicy.isAdultContent(title: nil, category: "AdÜlt"))
    }

    func testKeepsOrdinaryContentVisible() {
        XCTAssertFalse(IOSAdultContentPolicy.isAdultContent(title: "Family Movie", category: "Drama"))
        XCTAssertFalse(IOSAdultContentPolicy.isAdultContent(title: "Documentary", category: "Entertainment"))
        XCTAssertFalse(IOSAdultContentPolicy.isAdultContent(title: nil, category: nil))
    }
}
