import XCTest

/// Review shots and a walk-through of the TipKit tips and symbol animations. Not part of the regular suite:
/// it runs only when TEST_RUNNER_ATTN_TIPS_SHOTS=1, with a screen recording going alongside.
final class TipsShowcaseTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testTipsLight() throws { try walkThrough(dark: false) }
    @MainActor func testTipsDark() throws { try walkThrough(dark: true) }

    @MainActor private func walkThrough(dark: Bool) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ATTN_TIPS_SHOTS"] == "1", "Runs only for review shots")
        let tag = dark ? "dark" : "light"
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI", "-UITestShowTips"] + (dark ? ["-UITestDarkMode"] : [])
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        pause(2.5)
        shot("\(tag)-1-feed-tips")

        // The favorites popover sits over the toolbar; tapping outside it closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92)).tap()
        pause(1.5)
        shot("\(tag)-2-feed-swipe-tip")

        let markAll = app.buttons["Mark All as Read"].firstMatch
        if markAll.waitForExistence(timeout: 5) {
            markAll.tap()
            pause(2)
            if app.buttons["Undo"].exists { app.buttons["Undo"].tap() }
            pause(1)
        }

        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        pause(2)
        shot("\(tag)-3-story-top")
        app.swipeUp(velocity: .slow)
        pause(1.5)
        shot("\(tag)-4-story-tips")

        let save = app.buttons["Save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        pause(0.25)
        shot("\(tag)-5-save-bounce")
        pause(1.5)
        shot("\(tag)-6-saved")

        let next = app.buttons["Next tweet"].firstMatch
        for _ in 0..<3 where next.waitForExistence(timeout: 3) && next.isHittable {
            next.tap()
            pause(1.2)
        }
        shot("\(tag)-7-after-next")
    }

    private func pause(_ s: TimeInterval) { Thread.sleep(forTimeInterval: s) }

    @MainActor private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
