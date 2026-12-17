import XCTest

final class StoryFlowTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testOpenStoryShowsTimelineAndTweets() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        snapshot(app, "feed")

        let firstRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10))
        firstRow.tap()

        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10), "Story should load its timeline")
        snapshot(app, "story-top")

        // The Next arrow stays hidden over the summary and appears once the Timeline or Tweets are on screen.
        let next = app.buttons["Next tweet"]
        for _ in 0..<6 where !next.exists { app.swipeUp() }
        XCTAssertTrue(next.waitForExistence(timeout: 5), "Jump button should appear once the timeline is on screen")

        next.tap(); next.tap()
        snapshot(app, "story-tweets")

        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Remove from Saved"].waitForExistence(timeout: 5))
        // Scrolling the story down minimizes the tab bar to Feed and Search; tapping the minimized tab brings every tab back.
        let saved = app.buttons["Saved"].firstMatch
        if !saved.exists {
            let minimized = app.buttons.matching(NSPredicate(format: "label == 'Feed' AND value == 'Collapsed'")).firstMatch
            // iOS 27.3 leaves the minimized bar out of the accessibility tree, so tap where it sits: bottom left.
            if minimized.exists { minimized.tap() }
            else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.13, dy: 0.944)).tap() }
        }
        XCTAssertTrue(saved.waitForExistence(timeout: 5), "Tab bar should expand to show the Saved tab")
        app.buttons["Saved"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch.waitForExistence(timeout: 10))
        snapshot(app, "saved")
    }

    @MainActor private func snapshot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
