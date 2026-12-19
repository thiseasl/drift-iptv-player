import XCTest

final class DRIFTSourceSetupUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        executionTimeAllowance = 180
    }

    func testHomeAndXtreamSourceFieldsAreAccessible() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["home.brand"].waitForExistence(timeout: 10))

        let sourcePicker = app.segmentedControls["source.type.picker"]
        XCTAssertTrue(sourcePicker.waitForExistence(timeout: 5))

        let xtreamOption = sourcePicker.buttons["Xtream Codes"]
        XCTAssertTrue(xtreamOption.exists)
        xtreamOption.tap()

        XCTAssertTrue(app.textFields["source.xtream.server"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["source.xtream.username"].exists)
        XCTAssertTrue(app.secureTextFields["source.xtream.password"].exists)
    }

    func testSourcePickerExposesM3UAndLocalFileModes() {
        let app = XCUIApplication()
        app.launch()

        let sourcePicker = app.segmentedControls["source.type.picker"]
        XCTAssertTrue(sourcePicker.waitForExistence(timeout: 10))
        XCTAssertTrue(sourcePicker.buttons["M3U URL"].exists)
        XCTAssertTrue(sourcePicker.buttons["M3U file"].exists)
        XCTAssertTrue(sourcePicker.buttons["Xtream Codes"].exists)
    }

    func testProfileCanBeCreatedAndDeletedFromTheProfileMenu() {
        let app = XCUIApplication()
        app.launch()

        let profileMenu = app.descendants(matching: .any)["profile.menu"]
        XCTAssertTrue(profileMenu.waitForExistence(timeout: 10))
        profileMenu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

        let addProfile = app.buttons["Add profile"]
        XCTAssertTrue(addProfile.waitForExistence(timeout: 5))
        addProfile.tap()

        let nameField = app.alerts["Create profile"].textFields["Profile name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        let profileName = "UI Test \(UUID().uuidString.prefix(6))"
        nameField.tap()
        nameField.typeText(profileName)
        app.buttons["Create"].tap()

        XCTAssertTrue(profileMenu.label.contains(profileName))

        profileMenu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let deleteProfile = app.buttons["Delete current profile"]
        XCTAssertTrue(deleteProfile.waitForExistence(timeout: 5))
        deleteProfile.tap()

        let confirmDelete = app.buttons["Delete profile and its local data"]
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: 5))
        confirmDelete.tap()

        XCTAssertTrue(profileMenu.waitForExistence(timeout: 5))
        XCTAssertTrue(profileMenu.label.contains("Default"))
    }

    func testInvalidM3UURLIsRejectedBeforeNetworkRequest() {
        let app = XCUIApplication()
        app.launch()

        let playlistURL = app.textFields["source.m3u.url"]
        XCTAssertTrue(playlistURL.waitForExistence(timeout: 10))
        playlistURL.tap()
        playlistURL.typeText("not-a-url")
        app.buttons["source.m3u.connect"].tap()

        let error = app.staticTexts["source.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(error.label, "Enter a valid HTTP or HTTPS playlist URL.")
    }

    func testActivePlaylistCanBeRenamedAndRestored() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing-seed-playlist"]
        app.launch()

        let playlistMenu = app.descendants(matching: .any)["playlist.menu"]
        XCTAssertTrue(playlistMenu.waitForExistence(timeout: 10))

        let originalName = playlistMenu.label.replacingOccurrences(of: "Active playlist: ", with: "")
        playlistMenu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let renameAction = app.buttons["Rename active playlist"]
        XCTAssertTrue(renameAction.waitForExistence(timeout: 5))
        renameAction.tap()

        let nameField = app.alerts["Rename playlist"].textFields["Playlist name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        let renamed = "UI Playlist \(UUID().uuidString.prefix(6))"
        nameField.tap()
        let originalFieldValue = nameField.value as? String ?? ""
        nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: originalFieldValue.count) + renamed)
        app.buttons["Save"].tap()
        XCTAssertTrue(playlistMenu.label.contains(renamed))

        playlistMenu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(renameAction.waitForExistence(timeout: 5))
        renameAction.tap()
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        let renamedFieldValue = nameField.value as? String ?? ""
        nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: renamedFieldValue.count) + originalName)
        app.buttons["Save"].tap()

        XCTAssertTrue(playlistMenu.label.contains(originalName))
    }
    func testInvalidXtreamPortIsRejectedBeforeNetworkRequest() {
        let app = XCUIApplication()
        app.launch()

        let sourcePicker = app.segmentedControls["source.type.picker"]
        XCTAssertTrue(sourcePicker.waitForExistence(timeout: 10))
        sourcePicker.buttons["Xtream Codes"].tap()

        let server = app.textFields["source.xtream.server"]
        XCTAssertTrue(server.waitForExistence(timeout: 5))
        server.tap()
        server.typeText("https://provider.example:65536")
        app.buttons["source.xtream.connect"].tap()

        let error = app.staticTexts["source.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(error.label, "Enter a valid Xtream server address using HTTP or HTTPS.")
    }

}
