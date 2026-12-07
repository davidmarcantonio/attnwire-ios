import XCTest

/// App Store screenshots. Not part of the regular suite's assertions about behavior: run it alone with
/// `scripts/attn-store-shots`, which picks the 6.9" iPhone and 13" iPad simulators, fixes the status bar,
/// and files the PNGs by App Store Connect display type. Uses the bundled fixtures so shots are repeatable.
final class StoreScreenshotTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testStoreScreenshots() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ATTN_STORE_SHOTS"] == "1",
                          "Store screenshots run only from scripts/attn-store-shots")
        if UIDevice.current.userInterfaceIdiom == .pad { useFullScreenApps() }
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        settle()
        shot("01-feed")

        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.buttons["Next tweet"].waitForExistence(timeout: 10))
        settle()
        shot("02-story")

        app.buttons["TL;DR"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Quillon AI countersues'")).firstMatch
            .waitForExistence(timeout: 10))
        settle()
        shot("03-tldr")

        app.buttons["Trending"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1, Lumora' OR label BEGINSWITH 'Lumora'"))
            .firstMatch.waitForExistence(timeout: 10))
        settle()
        shot("04-trending")

        app.buttons["Search"].firstMatch.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("meridian\n")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Meridian'")).firstMatch
            .waitForExistence(timeout: 10))
        settle()
        shot("05-search")
    }

    /// iPad simulators start in windowed multitasking, which draws a resize grabber in the window's corner.
    /// Switch to Full Screen Apps in Settings so the shots show the app edge to edge. Best effort: if
    /// Settings changes its labels, the shots still get taken, with the grabber.
    @MainActor private func useFullScreenApps() {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        defer { settings.terminate() }
        let item = settings.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Multitasking'")).firstMatch
        var tries = 0
        while !item.waitForExistence(timeout: 2) && tries < 6 {
            settings.swipeUp(); tries += 1
        }
        guard item.exists else { shot("zz-settings-debug"); return }
        item.tap()
        let full = settings.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Full Screen'")).firstMatch
        guard full.waitForExistence(timeout: 5) else { shot("zz-settings-debug"); return }
        full.tap()
        Thread.sleep(forTimeInterval: 1)
    }

    /// Let scroll-edge effects and image loads finish so the frame is clean.
    private func settle() { Thread.sleep(forTimeInterval: 1.5) }

    @MainActor private func shot(_ name: String) {
        // XCUIScreen.main is the iPhone Duo's outer screen even when it's unfolded and dark. Shoot the lit
        // screen: a dark one compresses to almost nothing, so keep the largest PNG.
        let shots = XCUIScreen.screens.map { $0.screenshot() }
        let lit = shots.max { $0.pngRepresentation.count < $1.pngRepresentation.count } ?? XCUIScreen.main.screenshot()
        let a = XCTAttachment(screenshot: lit)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
