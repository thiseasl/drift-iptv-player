import XCTest
@testable import DRIFT

final class IOSPlaylistStoreTests: XCTestCase {
    private let recordsKey = "drift.saved.playlists.v1"
    private let activeIDKey = "drift.active.playlist.id"
    private let credentialKeys = [
        "m3u-url", "file-name", "xmltv-url",
        "xtream-server", "xtream-username", "xtream-password"
    ]

    private func preserveStoreState(_ body: () -> Void) -> () -> Void {
        let defaults = UserDefaults.standard
        let records = defaults.data(forKey: recordsKey)
        let activeID = defaults.string(forKey: activeIDKey)
        var createdIDs: [String] = []
        body()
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
            for id in createdIDs {
                for key in self.credentialKeys {
                    _ = KeychainStore.delete(account: "saved-playlist.\(id).\(key)")
                }
            }
        }
    }

    func testSavedPlaylistRestoresItsSourceConfiguration() throws {
        let baseline = IOSPlaylistStore.load()
        guard baseline.count < IOSPlaylistStore.maximumPlaylists else {
            throw XCTSkip("No saved-playlist slot is available for this isolated test.")
        }
        let restore = preserveStoreState {}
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
        let baseline = IOSPlaylistStore.load()
        guard baseline.count < IOSPlaylistStore.maximumPlaylists else {
            throw XCTSkip("No saved-playlist slot is available for this isolated test.")
        }
        let restore = preserveStoreState {}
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
        XCTAssertThrowsError(try IOSPlaylistStore.rename(id: createdIDs.last == saved.id ? saved.id : createdIDs.last!, name: duplicateName))
    }
}
