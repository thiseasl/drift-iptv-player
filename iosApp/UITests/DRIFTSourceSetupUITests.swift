import XCTest

final class DRIFTSourceSetupUITests: XCTestCase {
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
}
