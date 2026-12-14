import XCTest
@testable import DRIFT

final class IOSProfileStoreTests: XCTestCase {
    func testKidsModeIsScopedToEachProfile() {
        let firstProfile = "test-kids-\(UUID().uuidString)"
        let secondProfile = "test-adult-\(UUID().uuidString)"
        defer {
            IOSProfileStore.setKidsMode(false, profileID: firstProfile)
            IOSProfileStore.setKidsMode(false, profileID: secondProfile)
        }

        IOSProfileStore.setKidsMode(true, profileID: firstProfile)

        XCTAssertTrue(IOSProfileStore.loadKidsProfileIDs().contains(firstProfile))
        XCTAssertFalse(IOSProfileStore.loadKidsProfileIDs().contains(secondProfile))
    }

    func testDeletingProfileClearsItsKidsMode() {
        let profileID = "test-delete-\(UUID().uuidString)"
        IOSProfileStore.setKidsMode(true, profileID: profileID)

        IOSProfileStore.deleteProfileData(profileID: profileID)

        XCTAssertFalse(IOSProfileStore.loadKidsProfileIDs().contains(profileID))
    }
}
