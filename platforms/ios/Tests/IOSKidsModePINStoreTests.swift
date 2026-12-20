import XCTest
@testable import DRIFT

final class IOSKidsModePINStoreTests: XCTestCase {
    override func setUp() {
        super.setUp()
        KeychainStore.useInMemoryStorageForTesting()
    }

    override func tearDown() {
        KeychainStore.resetInMemoryStorageForTesting()
        super.tearDown()
    }

    func testRejectsShortNonNumericAndUnconfirmedPins() {
        XCTAssertFalse(IOSKidsModePINStore.isValidPIN("12345"))
        XCTAssertFalse(IOSKidsModePINStore.isValidPIN("1234567890123"))
        XCTAssertFalse(IOSKidsModePINStore.isValidPIN("12ab56"))
        XCTAssertFalse(IOSKidsModePINStore.save("12345"))
        XCTAssertFalse(IOSKidsModePINStore.hasPIN)
    }

    func testStoresAHashAndAcceptsOnlyTheMatchingPin() {
        XCTAssertTrue(IOSKidsModePINStore.save("246810"))
        XCTAssertTrue(IOSKidsModePINStore.hasPIN)
        XCTAssertEqual(IOSKidsModePINStore.pinIsAvailable(), true)
        XCTAssertTrue(IOSKidsModePINStore.verify("246810"))
        XCTAssertFalse(IOSKidsModePINStore.verify("246811"))
        XCTAssertNotEqual(KeychainStore.load(account: "kids-mode-pin-hash"), "246810")
    }
}
