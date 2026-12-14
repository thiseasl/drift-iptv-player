import XCTest
@testable import DRIFT

final class IOSPlaylistStoreTests: XCTestCase {
    func testSavedPlaylistRestoresItsSourceConfiguration() throws {
        let baseline = IOSPlaylistStore.load()
        guard !baseline.isEmpty, baseline.count < IOSPlaylistStore.maximumPlaylists else {
            throw XCTSkip("No saved-playlist slot is available for this isolated test.")
        }
        let previousActiveID = IOSPlaylistStore.activeID()
        var createdID: String? = nil
        let config = IOSPlaylistConfiguration(
            playlistURL: "https://example.invalid/list.m3u",
            localFileName: "",
            xmltvURL: "https://example.invalid/guide.xml",
            xtreamServer: "https://provider.example.invalid",
            xtreamUsername: "test-user",
            xtreamPassword: "test-password"
        )

        defer {
            if let createdID,
               IOSPlaylistStore.load().contains(where: { $0.id == createdID }),
               IOSPlaylistStore.load().count > 1 {
                _ = try? IOSPlaylistStore.delete(id: createdID)
            }
            if let previousActiveID,
               IOSPlaylistStore.load().contains(where: { $0.id == previousActiveID }) {
                IOSPlaylistStore.setActiveID(previousActiveID)
            }
        }

        let saved = try IOSPlaylistStore.save(
            name: "Test playlist \(UUID().uuidString.prefix(6))",
            existingID: nil,
            sourceType: "Xtream",
            configuration: config
        )
        createdID = saved.id
        XCTAssertEqual(saved.id, IOSPlaylistStore.activeID())
        XCTAssertEqual(IOSPlaylistStore.configuration(for: saved.id).xtreamPassword, config.xtreamPassword)
        XCTAssertEqual(IOSPlaylistStore.configuration(for: saved.id).playlistURL, config.playlistURL)

        let renamed = try IOSPlaylistStore.rename(id: saved.id, name: "Renamed test playlist")
        XCTAssertEqual(renamed.first(where: { $0.id == saved.id })?.name, "Renamed test playlist")
        let deleted = try IOSPlaylistStore.delete(id: saved.id)
        XCTAssertEqual(deleted.removed.id, saved.id)
        XCTAssertFalse(IOSPlaylistStore.load().contains(where: { $0.id == saved.id }))
    }

    func testPlaylistNamesAreRequiredAndUnique() throws {
        let baseline = IOSPlaylistStore.load()
        guard !baseline.isEmpty, baseline.count < IOSPlaylistStore.maximumPlaylists else {
            throw XCTSkip("No saved-playlist slot is available for this isolated test.")
        }
        let saved = try IOSPlaylistStore.save(
            name: "Unique test \(UUID().uuidString.prefix(6))",
            existingID: nil,
            sourceType: "M3U",
            configuration: IOSPlaylistConfiguration(playlistURL: "https://example.invalid/test.m3u")
        )
        defer {
            if IOSPlaylistStore.load().count > 1 {
                _ = try? IOSPlaylistStore.delete(id: saved.id)
            }
        }

        XCTAssertThrowsError(try IOSPlaylistStore.rename(id: saved.id, name: "   "))
        XCTAssertThrowsError(try IOSPlaylistStore.rename(id: saved.id, name: baseline[0].name))
    }
}
