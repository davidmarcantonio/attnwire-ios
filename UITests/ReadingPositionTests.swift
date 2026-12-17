import XCTest

/// Reopening a story puts the reader back where they were.
final class ReadingPositionTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testPositionSurvivesSlowTweetsInAllMode() throws { try reopen(["-UITestTweetsDisplay", "all"]) }
    @MainActor func testPositionSurvivesSlowTimelineInKeyTweets() throws { try reopen([]) }

    /// `-UITestSlowExtras`: the timeline and tweets arrive well after the story text.
    @MainActor private func reopen(_ args: [String]) throws {
        let app = XCUIApplication.launched(["-UITestSlowExtras", "1500"] + args)
        app.openStory()
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        sleep(2)
        let heading = app.buttons["tweets-toggle"]
        for _ in 0..<12 where !heading.exists || heading.frame.minY > app.frame.height * 0.2 {
            let y = heading.exists ? heading.frame.minY : -1
            app.scrollPage(by: 0.3)
            if y >= 0, heading.exists, abs(heading.frame.minY - y) < 1 { break }
        }
        sleep(1)
        let before = try XCTUnwrap(app.tweetAuthorsOnScreen().first, "A tweet should be on screen")
        attach(app, "before-leaving")

        app.goBackToFeed()
        app.openStory()
        XCTAssertTrue(app.buttons["tweets-toggle"].waitForExistence(timeout: 10)
                      || !app.tweetAuthorsOnScreen().isEmpty)
        sleep(5)
        attach(app, "after-reopening")
        let after = app.tweetAuthorsOnScreen().first { $0.label == before.label }
        let y = try XCTUnwrap(after, "\(before.label) should be back on screen").frame.minY
        // The item that was cut by the top bar is now whole, so the page can sit up to one card lower.
        XCTAssertEqual(y, before.frame.minY, accuracy: 220)
    }

    /// Someone already reading when the tweets arrive must not be moved.
    @MainActor func testLateRestoreLeavesAReaderWhoScrolledAlone() throws {
        let app = XCUIApplication.launched(["-UITestSlowExtras", "4000", "-UITestTweetsDisplay", "all"])
        app.openStory()
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 15))
        sleep(5)
        for _ in 0..<6 { app.scrollPage(by: 0.5) }
        XCTAssertFalse(app.tweetAuthorsOnScreen().isEmpty)
        app.goBackToFeed()
        app.openStory()
        let title = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell Bank Sells'")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        app.scrollPage(by: 0.05)
        let y = title.frame.minY
        sleep(9)
        XCTAssertTrue(app.buttons["timeline-toggle"].exists || app.buttons["tweets-toggle"].exists, "The rest should have loaded")
        XCTAssertTrue(title.exists)
        XCTAssertEqual(title.frame.minY, y, accuracy: 2, "The page shouldn't move under a reader who has started scrolling")
    }
}
