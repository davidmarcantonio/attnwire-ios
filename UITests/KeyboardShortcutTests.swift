import XCTest

/// A story page's shortcuts with a hardware keyboard, pressed more than once.
final class KeyboardShortcutTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// Each press of ] must go one tweet further, not back to the one the first press found.
    @MainActor func testRightBracketMovesOnEveryPress() throws {
        let app = XCUIApplication.launched(["-UITestTweetsDisplay", "all"])
        app.openStory()
        let next = app.buttons["Next tweet"]
        for _ in 0..<8 where !next.exists { app.scrollPage(by: 0.3) }
        XCTAssertTrue(next.waitForExistence(timeout: 5), "The arrow should show among the tweets")
        for press in 1...4 {
            let before = app.tweetAuthorsOnScreen().map { "\($0.label) \($0.frame.minY)" }
            app.typeKey("]", modifierFlags: [])
            sleep(1)
            XCTAssertNotEqual(app.tweetAuthorsOnScreen().map { "\($0.label) \($0.frame.minY)" }, before, "Press \(press) didn't move the page")
        }
    }

    /// J and K step from the story on screen, and S saves then removes it.
    @MainActor func testStoryKeysFollowTheStoryOnScreen() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory()
        assertHeadline(app, "Brightwell Bank Sells")
        app.typeKey("j", modifierFlags: [])
        assertHeadline(app, "Oriel Systems Benchmarks")
        app.typeKey("k", modifierFlags: [])
        assertHeadline(app, "Brightwell Bank Sells")
        app.typeKey("j", modifierFlags: [])
        assertHeadline(app, "Oriel Systems Benchmarks")

        app.typeKey("s", modifierFlags: [])
        XCTAssertTrue(app.buttons["Remove from Saved"].waitForExistence(timeout: 5), "S should save")
        app.typeKey("s", modifierFlags: [])
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 5), "S again should remove")
    }

    /// O is in the More menu too, and must work without opening it.
    @MainActor func testOOpensTheStoryOnTheWeb() throws {
        let app = XCUIApplication.launched()
        app.openStory()
        assertHeadline(app, "Brightwell Bank Sells")
        app.typeKey("o", modifierFlags: [])
        assertReader(app, "story-on-the-web")
    }

    /// The title at the top of the page; the same title may also be a row in the timeline further down.
    @MainActor private func assertHeadline(_ app: XCUIApplication, _ title: String, line: UInt = #line) {
        let heading = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 10), "\(title) should open", line: line)
        sleep(1)
        XCTAssertLessThan(heading.frame.minY, app.frame.height * 0.25, "\(title) should be the headline", line: line)
    }
}
