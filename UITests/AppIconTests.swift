import XCTest

/// Picking an alternate icon in Settings must change the Home Screen icon. The screenshots of the picker and the
/// Home Screen before and after are kept for design review.
final class AppIconTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testPickingPaperIconChangesHomeScreenIcon() throws { try pick("Paper") }
    @MainActor func testPickingNightIconChangesHomeScreenIcon() throws { try pick("Night") }

    @MainActor private func pick(_ name: String) throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        XCUIDevice.shared.press(.home)
        sleep(3)
        attach(XCUIScreen.main.screenshot(), "home-before-\(name)")
        app.activate()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))

        let picker = app.buttons["App Icon"].firstMatch
        XCTAssertTrue(AccentMenuTests.scroll(to: picker, below: app.navigationBars["Settings"]), "App Icon picker not found")
        picker.tap()
        let row = app.buttons[name].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "App Icon list didn't open")
        sleep(1)
        attach(app.screenshot(), "picker-\(name)")
        row.tap()

        // iOS confirms a successful change with an alert from SpringBoard.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "iOS never confirmed the icon change")
        attach(springboard.screenshot(), "icon-changed-alert-\(name)")
        alert.buttons["OK"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))

        XCUIDevice.shared.press(.home)
        sleep(3)
        attach(XCUIScreen.main.screenshot(), "home-after-\(name)")
    }

    private func attach(_ shot: XCUIScreenshot, _ name: String) {
        let a = XCTAttachment(screenshot: shot)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
