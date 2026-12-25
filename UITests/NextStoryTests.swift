import XCTest

/// Next Story and Previous Story in the More menu.
final class NextStoryTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// The page, and what Save stores, must both be the story now on screen.
    @MainActor func testNextStoryShowsAndSavesTheNewStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory()
        XCTAssertTrue(heading(app, "Brightwell Bank Sells").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))

        app.buttons["More"].firstMatch.tap()
        app.buttons["Next Story"].tap()
        XCTAssertTrue(heading(app, "Oriel Systems Benchmarks").waitForExistence(timeout: 10), "Next Story should show the next story")
        sleep(1)
        XCTAssertLessThan(heading(app, "Oriel Systems Benchmarks").frame.minY, app.frame.height * 0.25, "It should be the page's headline")
        // The old title may still be a row in the fixture's timeline, further down.
        let old = heading(app, "Brightwell Bank Sells")
        XCTAssertTrue(!old.exists || old.frame.minY > app.frame.height * 0.25, "The old story should be gone")
        attach(app, "next-story")

        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Remove from Saved"].waitForExistence(timeout: 5))
        app.buttons["Saved"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Saved"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.feedRow("Oriel Systems Benchmarks").waitForExistence(timeout: 5), "Save should keep the story on screen")
        XCTAssertFalse(app.feedRow("Brightwell").exists)
        attach(app, "next-story-saved")

        app.feedRow("Oriel Systems Benchmarks").tap()
        XCTAssertTrue(heading(app, "Oriel Systems Benchmarks").waitForExistence(timeout: 10))
    }

    @MainActor func testPreviousStoryGoesBack() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory("Oriel")
        XCTAssertTrue(heading(app, "Oriel Systems Benchmarks").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        app.buttons["More"].firstMatch.tap()
        app.buttons["Previous Story"].tap()
        XCTAssertTrue(heading(app, "Brightwell Bank Sells").waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertFalse(heading(app, "Oriel Systems Benchmarks").exists)
    }

    @MainActor private func heading(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }
}
