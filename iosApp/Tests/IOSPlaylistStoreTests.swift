import XCTest
@testable import DRIFT

final class IOSPlaylistStoreTests: XCTestCase {
    private let recordsKey = "drift.saved.playlists.v1"
    private let activeIDKey = "drift.active.playlist.id"
    private let credentialKeys = [
        "m3u-url", "file-name", "xmltv-url",
        "xtream-server", "xtream-username", "xtream-password"
    ]

    private func makeRestoreAction() -> () -> Void {
        let defaults = UserDefaults.standard
        let records = defaults.data(forKey: recordsKey)
        let activeID = defaults.string(forKey: activeIDKey)
        return {
            if let records {
                defaults.set(records, forKey: self.recordsKey)
            } else {
                defaults.removeObject(forKey: self.recordsKey)
            }
            if let activeID {
                defaults.set(activeID, forKey: self.activeIDKey)
            } else {
                defaults.removeObject(forKey: self.activeIDKey)
            }
        }
    }

    func testSavedPlaylistRestoresItsSourceConfiguration() throws {
        KeychainStore.useInMemoryStorageForTesting()
        defer { KeychainStore.resetInMemoryStorageForTesting() }
        let baseline = IOSPlaylistStore.load()
        guard baseline.count < IOSPlaylistStore.maximumPlaylists else {
            throw XCTSkip("No saved-playlist slot is available for this isolated test.")
        }
        let restore = makeRestoreAction()
        var createdIDs: [String] = []
        defer {
            // Restore UserDefaults and remove only the Keychain entries created by this test.
            restore()
            for id in createdIDs {
                for key in credentialKeys {
                    _ = KeychainStore.delete(account: "saved-playlist.\(id).\(key)")
                }
            }
        }

        let config = IOSPlaylistConfiguration(
            playlistURL: "https://example.invalid/list.m3u",
            localFileName: "",
            xmltvURL: "https://example.invalid/guide.xml",
            xtreamServer: "https://provider.example.invalid",
            xtreamUsername: "test-user",
            xtreamPassword: "test-password"
        )
        let saved = try IOSPlaylistStore.save(
            name: "Test playlist \(UUID().uuidString.prefix(6))",
            existingID: nil,
            sourceType: "Xtream",
            configuration: config
        )
        createdIDs.append(saved.id)
        XCTAssertEqual(saved.id, IOSPlaylistStore.activeID())
        XCTAssertEqual(IOSPlaylistStore.configuration(for: saved.id).xtreamPassword, config.xtreamPassword)
        XCTAssertEqual(IOSPlaylistStore.configuration(for: saved.id).playlistURL, config.playlistURL)

        if baseline.isEmpty {
            let fallback = try IOSPlaylistStore.save(
                name: "Test fallback \(UUID().uuidString.prefix(6))",
                existingID: nil,
                sourceType: "M3U",
                configuration: IOSPlaylistConfiguration(playlistURL: "https://example.invalid/other.m3u")
            )
            createdIDs.append(fallback.id)
        }

        let renamed = try IOSPlaylistStore.rename(id: saved.id, name: "Renamed test playlist")
        XCTAssertEqual(renamed.first(where: { $0.id == saved.id })?.name, "Renamed test playlist")
        let deleted = try IOSPlaylistStore.delete(id: saved.id)
        XCTAssertEqual(deleted.removed.id, saved.id)
        XCTAssertFalse(IOSPlaylistStore.load().contains(where: { $0.id == saved.id }))
    }

    func testPlaylistNamesAreRequiredAndUnique() throws {
        KeychainStore.useInMemoryStorageForTesting()
        defer { KeychainStore.resetInMemoryStorageForTesting() }
        let baseline = IOSPlaylistStore.load()
        guard baseline.count < IOSPlaylistStore.maximumPlaylists else {
            throw XCTSkip("No saved-playlist slot is available for this isolated test.")
        }
        let restore = makeRestoreAction()
        var createdIDs: [String] = []
        defer {
            restore()
            for id in createdIDs {
                for key in credentialKeys {
                    _ = KeychainStore.delete(account: "saved-playlist.\(id).\(key)")
                }
            }
        }

        let saved = try IOSPlaylistStore.save(
            name: "Unique test \(UUID().uuidString.prefix(6))",
            existingID: nil,
            sourceType: "M3U",
            configuration: IOSPlaylistConfiguration(playlistURL: "https://example.invalid/test.m3u")
        )
        createdIDs.append(saved.id)

        let duplicateName: String
        if let existing = baseline.first {
            duplicateName = existing.name
        } else {
            let second = try IOSPlaylistStore.save(
                name: "Second test \(UUID().uuidString.prefix(6))",
                existingID: nil,
                sourceType: "M3U",
                configuration: IOSPlaylistConfiguration(playlistURL: "https://example.invalid/second.m3u")
            )
            createdIDs.append(second.id)
            duplicateName = saved.name
        }

        XCTAssertThrowsError(try IOSPlaylistStore.rename(id: saved.id, name: "   "))
        let duplicateTargetID = createdIDs.last ?? saved.id
        XCTAssertThrowsError(try IOSPlaylistStore.rename(id: duplicateTargetID, name: duplicateName))
    }

    func testPlaylistLimitAndLastPlaylistProtection() throws {
        KeychainStore.useInMemoryStorageForTesting()
        defer { KeychainStore.resetInMemoryStorageForTesting() }
        let defaults = UserDefaults.standard
        let restore = makeRestoreAction()
        var createdIDs: [String] = []
        defer {
            restore()
            for id in createdIDs {
                for key in credentialKeys {
                    _ = KeychainStore.delete(account: "saved-playlist.\(id).\(key)")
                }
            }
        }

        // Run against an isolated empty store and restore the user's state afterwards.
        defaults.removeObject(forKey: recordsKey)
        defaults.removeObject(forKey: activeIDKey)

        for index in 1...IOSPlaylistStore.maximumPlaylists {
            let saved = try IOSPlaylistStore.save(
                name: "Limit test \(index) \(UUID().uuidString.prefix(4))",
                existingID: nil,
                sourceType: "M3U",
                configuration: IOSPlaylistConfiguration(
                    playlistURL: "https://example.invalid/\(index).m3u"
                )
            )
            createdIDs.append(saved.id)
        }

        XCTAssertEqual(IOSPlaylistStore.load().count, IOSPlaylistStore.maximumPlaylists)
        XCTAssertThrowsError(try IOSPlaylistStore.save(
            name: "Overflow test",
            existingID: nil,
            sourceType: "M3U",
            configuration: IOSPlaylistConfiguration(playlistURL: "https://example.invalid/overflow.m3u")
        ))

        for id in createdIDs.dropLast() {
            _ = try IOSPlaylistStore.delete(id: id)
        }
        XCTAssertEqual(IOSPlaylistStore.load().count, 1)
        XCTAssertThrowsError(try IOSPlaylistStore.delete(id: createdIDs.last!))
    }

    #if DEBUG
    func testUITestSeedCreatesMetadataWithoutProviderCredentials() throws {
        KeychainStore.useInMemoryStorageForTesting()
        defer { KeychainStore.resetInMemoryStorageForTesting() }
        let defaults = UserDefaults.standard
        let restore = makeRestoreAction()
        defaults.removeObject(forKey: recordsKey)
        defaults.removeObject(forKey: activeIDKey)
        defer { restore() }

        let seeded = try XCTUnwrap(IOSPlaylistStore.seedForUITesting())
        XCTAssertEqual(IOSPlaylistStore.load(), [seeded])
        XCTAssertEqual(IOSPlaylistStore.activeID(), seeded.id)

        let configuration = IOSPlaylistStore.configuration(for: seeded.id)
        XCTAssertTrue(configuration.playlistURL.isEmpty)
        XCTAssertTrue(configuration.localFileName.isEmpty)
        XCTAssertTrue(configuration.xtreamServer.isEmpty)
        XCTAssertTrue(configuration.xtreamUsername.isEmpty)
        XCTAssertTrue(configuration.xtreamPassword.isEmpty)
    }
    #endif
}
