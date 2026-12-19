import XCTest
@testable import DRIFT

final class IOSKeychainStoreTests: XCTestCase {
    override func setUp() {
        super.setUp()
        KeychainStore.useInMemoryStorageForTesting()
    }

    override func tearDown() {
        KeychainStore.resetInMemoryStorageForTesting()
        super.tearDown()
    }

    func testLoadResultReturnsNilOnlyWhenTheItemIsMissing() throws {
        XCTAssertNil(try KeychainStore.loadResult(account: "missing-session"))
    }

    func testLoadResultReturnsTheStoredValue() throws {
        XCTAssertTrue(KeychainStore.save("session-value", account: "auth-session"))
        XCTAssertEqual(try KeychainStore.loadResult(account: "auth-session"), "session-value")
    }

    func testLegacyLoadRemainsCompatibleWithMissingItems() {
        XCTAssertNil(KeychainStore.load(account: "missing-session"))
    }
}
