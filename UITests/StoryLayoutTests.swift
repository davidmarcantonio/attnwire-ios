import XCTest

/// The collapsible timeline and the Settings section order.
final class StoryLayoutTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// A 39-version timeline starts folded; opening it sticks for the next story opened.
    @MainActor func testLongTimelineStartsCollapsedAndRemembersChoice() throws {
        let app = launch(["-UITestLongTimeline"])
        openStory(app)
        let toggle = app.buttons["timeline-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.label, "Timeline, 39 versions")
        XCTAssertEqual(toggle.value as? String, "Collapsed")
        XCTAssertFalse(versionRow(app).exists, "A long timeline should start collapsed")
        shot(app, "timeline-collapsed")

        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "Expanded")
        XCTAssertTrue(versionRow(app).waitForExistence(timeout: 5))
        shot(app, "timeline-expanded")

        goBack(app)
        openStory(app)
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["timeline-toggle"].value as? String, "Expanded", "The choice should carry to the next story")
    }

    /// A short timeline starts open and folds on tap.
    @MainActor func testShortTimelineFoldsOnTap() throws {
        let app = launch([])
        openStory(app)
        let toggle = app.buttons["timeline-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "Expanded")
        XCTAssertTrue(versionRow(app).exists)
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "Collapsed")
        XCTAssertFalse(versionRow(app).exists)
    }

    /// Dragging Tweets above Timeline in Settings puts the tweets first on the story page.
    @MainActor func testSectionOrderPutsTweetsFirst() throws {
        let app = launch(["-UITestLongTimeline"])
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let orderRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Section Order'")).firstMatch
        // Swipe the form itself: on iPad Settings is a sheet, and a swipe on the app can land outside it.
        let form = app.collectionViews.firstMatch
        for _ in 0..<6 where !orderRow.isHittable { form.swipeUp() }
        XCTAssertTrue(orderRow.isHittable)
        shot(app, "settings-story-page")
        orderRow.tap()
        XCTAssertTrue(app.navigationBars["Section Order"].waitForExistence(timeout: 5))

        let tweetsHandle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder Tweets'")).firstMatch
        let timelineHandle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder Timeline'")).firstMatch
        XCTAssertTrue(tweetsHandle.waitForExistence(timeout: 5))
        tweetsHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.6, thenDragTo: timelineHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.0)))
        sleep(1)
        XCTAssertLessThan(tweetsHandle.frame.minY, timelineHandle.frame.minY, "Tweets should now be first")
        XCTAssertTrue(app.buttons["Reset to Default"].isEnabled)
        shot(app, "section-order")

        app.navigationBars["Section Order"].buttons.firstMatch.tap()
        XCTAssertTrue(orderRow.waitForExistence(timeout: 5))
        XCTAssertEqual(orderRow.label.contains("Tweets, Timeline"), true, "Row should summarise the new order: \(orderRow.label)")
        app.buttons["Done"].firstMatch.tap()

        openStory(app)
        let tweetsHeading = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Tweets'")).firstMatch
        XCTAssertTrue(tweetsHeading.waitForExistence(timeout: 10))
        let toggle = app.buttons["timeline-toggle"]
        // The timeline sits below every tweet, so scroll until it shows up.
        for _ in 0..<40 where !toggle.isHittable { app.swipeUp() }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertLessThan(tweetsHeading.frame.minY, toggle.frame.minY, "Tweets should come before the timeline")
    }

    /// Screens for the PR: the story page at the top, with the default order.
    @MainActor func testStoryPageScreenshots() throws {
        let app = launch(["-UITestLongTimeline"])
        openStory(app)
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        app.swipeUp()
        sleep(1)
        shot(app, "story-scrolled")
    }

    // MARK: - Helpers

    @MainActor private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"] + args
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor private func openStory(_ app: XCUIApplication) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        if !app.buttons["Next tweet"].waitForExistence(timeout: 10) { row.tap() }
        XCTAssertTrue(app.buttons["Next tweet"].waitForExistence(timeout: 10))
    }

    /// An earlier version's row in the timeline.
    @MainActor private func versionRow(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lenders'")).firstMatch
    }

    @MainActor private func goBack(_ app: XCUIApplication) {
        let back = app.navigationBars.firstMatch.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'BackButton' OR label == 'Back' OR label == 'Feed'")).firstMatch
        if back.exists { back.tap() }
        else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        }
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 5))
    }

    @MainActor private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
}
