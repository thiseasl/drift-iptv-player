import XCTest
@testable import DRIFT

final class IOSProfileStoreTests: XCTestCase {
    func testKidsModeIsScopedToEachProfile() {
        let firstProfile = "test-kids-\(UUID().uuidString)"
        let secondProfile = "test-adult-\(UUID().uuidString)"
        let profilesBefore = IOSProfileStore.loadProfiles()
        IOSProfileStore.saveProfiles(profilesBefore + [
            IOSProfile(id: firstProfile, name: "Temporary kids profile"),
            IOSProfile(id: secondProfile, name: "Temporary adult profile"),
        ])
        defer {
            IOSProfileStore.setKidsMode(false, profileID: firstProfile)
            IOSProfileStore.setKidsMode(false, profileID: secondProfile)
            IOSProfileStore.saveProfiles(profilesBefore)
        }

        IOSProfileStore.setKidsMode(true, profileID: firstProfile)

        XCTAssertTrue(IOSProfileStore.loadKidsProfileIDs().contains(firstProfile))
        XCTAssertFalse(IOSProfileStore.loadKidsProfileIDs().contains(secondProfile))
    }

    func testDisablingKidsModeOnlyAffectsSelectedProfile() {
        let firstProfile = "test-kids-off-\(UUID().uuidString)"
        let secondProfile = "test-kids-on-\(UUID().uuidString)"
        let profilesBefore = IOSProfileStore.loadProfiles()
        IOSProfileStore.saveProfiles(profilesBefore + [
            IOSProfile(id: firstProfile, name: "Temporary kids profile"),
            IOSProfile(id: secondProfile, name: "Temporary adult profile"),
        ])
        defer {
            IOSProfileStore.setKidsMode(false, profileID: firstProfile)
            IOSProfileStore.setKidsMode(false, profileID: secondProfile)
            IOSProfileStore.saveProfiles(profilesBefore)
        }

        IOSProfileStore.setKidsMode(true, profileID: firstProfile)
        IOSProfileStore.setKidsMode(true, profileID: secondProfile)
        IOSProfileStore.setKidsMode(false, profileID: firstProfile)

        XCTAssertFalse(IOSProfileStore.loadKidsProfileIDs().contains(firstProfile))
        XCTAssertTrue(IOSProfileStore.loadKidsProfileIDs().contains(secondProfile))
    }

    func testDeletingProfileClearsItsKidsMode() {
        let profileID = "test-delete-\(UUID().uuidString)"
        let profilesBefore = IOSProfileStore.loadProfiles()
        IOSProfileStore.saveProfiles(profilesBefore + [IOSProfile(id: profileID, name: "Temporary test profile")])
        IOSProfileStore.setKidsMode(true, profileID: profileID)

        IOSProfileStore.deleteProfileData(profileID: profileID)
        IOSProfileStore.saveProfiles(profilesBefore)

        XCTAssertFalse(IOSProfileStore.loadKidsProfileIDs().contains(profileID))
    }
}
