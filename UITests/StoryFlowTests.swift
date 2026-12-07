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

        let next = app.buttons["Next tweet"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "Story should show the jump button once tweets load")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Timeline'")).firstMatch.exists)
        snapshot(app, "story-top")

        next.tap(); next.tap()
        snapshot(app, "story-tweets")

        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Remove from Saved"].waitForExistence(timeout: 5))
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
