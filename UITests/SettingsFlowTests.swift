import XCTest

final class SettingsFlowTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testSettingsOpensAndShowsSections() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Status"].exists)
        shot(app, "settings-top")
        app.swipeUp(); app.swipeUp()
        shot(app, "settings-middle")
        app.swipeUp(); app.swipeUp()
        XCTAssertTrue(app.staticTexts["Saved stories are kept."].waitForExistence(timeout: 5))
        shot(app, "settings-bottom")
    }

    /// Saving a key swaps the entry rows for the key rows; the section must not keep the old rows' height as a blank gap.
    @MainActor func testSavingKeyLeavesNoGap() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        app.buttons["Settings"].firstMatch.tap()
        let field = app.secureTextFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap(); field.typeText("ui-test-key-KPQZ")
        app.buttons["Save Key"].tap()
        let keyRow = app.staticTexts["API Key"]
        XCTAssertTrue(keyRow.waitForExistence(timeout: 10))
        sleep(1)
        shot(app, "settings-key-saved")
        let status = app.staticTexts["Status"].frame
        let gap = keyRow.frame.minY - status.maxY
        XCTAssertLessThan(gap, 120, "Blank gap of \(Int(gap)) pt between Status and API Key")
    }

    @MainActor private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
}
