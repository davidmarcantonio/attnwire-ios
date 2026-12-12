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
        // XCUITest can't rotate an unfolded iPhone Duo, and app.frame claims portrait even in landscape. The window's
        // frame is right: stop here rather than shoot sideways. Turn the simulator by hand.
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(window.height, window.width, "Rotate the simulator to portrait before shooting")
        settle()
        let storyOnly = ProcessInfo.processInfo.environment["ATTN_STORE_STORY_ONLY"] == "1"
        if !storyOnly { shot("01-feed") }

        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        bringKeyTweetsUp(app)
        settle()
        shot("03-story")
        if storyOnly { return }
        // Scrolling down shrank the iPhone's tab bar to the current tab. Relaunch to get the others back.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["TL;DR"].firstMatch.waitForExistence(timeout: 15))

        app.buttons["TL;DR"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Quillon AI countersues'")).firstMatch
            .waitForExistence(timeout: 10))
        settle()
        shot("04-tldr")

        app.buttons["Trending"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1, Lumora' OR label BEGINSWITH 'Lumora'"))
            .firstMatch.waitForExistence(timeout: 10))
        settle()
        shot("05-trending")

        app.buttons["Search"].firstMatch.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("meridian\n")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Meridian'")).firstMatch
            .waitForExistence(timeout: 10))
        settle()
        shot("06-search")

        if ProcessInfo.processInfo.environment["ATTN_STORE_NO_WIDGET"] == "1" { return }
        // The TL;DR tab above shared its bullets with the widget; put the large TL;DR widget on the Home Screen.
        addTLDRWidget()
        shot("02-widget")
    }

    /// Adds the large TL;DR widget to the first Home Screen page through SpringBoard's widget gallery.
    @MainActor private func addTLDRWidget() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        let pages = springboard.pageIndicators.firstMatch
        var swipes = 0
        while pages.exists, !(pages.value as? String ?? "").hasPrefix("Page 1 ") && swipes < 5 {
            springboard.swipeRight(); swipes += 1
            Thread.sleep(forTimeInterval: 1)
        }
        // Long-press an empty spot near the bottom of the page to enter edit mode.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78)).press(forDuration: 2)
        let edit = springboard.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        removeOtherWidgets(springboard)
        edit.tap()
        let add = springboard.buttons["Add Widget"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let search = springboard.searchFields["Search Widgets"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Attnwire")
        let cell = springboard.cells["Attnwire"].firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.tap()
        // The gallery pages through Small, Medium and Large.
        let large = springboard.buttons.matching(NSPredicate(format: "label == 'Attnwire, TL;DR' AND value CONTAINS 'Large'")).firstMatch
        var tries = 0
        while !large.waitForExistence(timeout: 2) && tries < 4 {
            springboard.swipeLeft(); tries += 1
        }
        XCTAssertTrue(large.exists, "Large TL;DR widget not found in the gallery")
        springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        let done = springboard.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        Thread.sleep(forTimeInterval: 4)  // let the widget render its timeline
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

    /// Clears the simulator's stock widgets from the visible page. Apple's News widget shows live headlines,
    /// which must not end up in store screenshots, and the TL;DR widget reads better on its own.
    @MainActor private func removeOtherWidgets(_ springboard: XCUIApplication) {
        let screen = springboard.windows.firstMatch.frame
        for _ in 0..<8 {
            let widgets = springboard.icons.matching(NSPredicate(format: "value BEGINSWITH 'Widget'")).allElementsBoundByIndex
            guard let widget = widgets.first(where: { screen.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }) else { return }
            widget.buttons["DeleteButton"].firstMatch.tap()
            let remove = springboard.buttons["Remove"].firstMatch
            if remove.waitForExistence(timeout: 3) { remove.tap() }
            Thread.sleep(forTimeInterval: 1)
        }
    }

    /// Scrolls the story until the Tweets heading sits just under the navigation bar, so the key tweets fill the
    /// frame. The iPad fits the summary, timeline and key tweets without scrolling, so its page stays at the top.
    /// Drags end in a hold: a flick would coast past the heading.
    @MainActor private func bringKeyTweetsUp(_ app: XCUIApplication) {
        let heading = app.buttons["tweets-toggle"]
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCTAssertTrue(heading.waitForExistence(timeout: 5) && heading.isHittable)
            return
        }
        // Measure and drag in the window, not the app: on an unfolded iPhone Duo the app's coordinates don't turn with
        // the screen, so a drag up can land as a drag down.
        let window = app.windows.firstMatch
        let height = window.frame.height
        let target: CGFloat = 0.125
        let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
        var lastY = CGFloat.infinity
        for _ in 0..<30 {
            var step: CGFloat = 0.25
            if heading.exists {
                let y = heading.frame.minY / height
                if y - target < 0.02 || abs(lastY - y) < 0.002 { break }
                lastY = y
                step = min(step, y - target)
            }
            from.press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75 - step)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertTrue(heading.isHittable, "The Tweets heading should be on screen")
        XCTAssertTrue(app.buttons["tweets-show-all"].exists, "The story should open on its key tweets")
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
