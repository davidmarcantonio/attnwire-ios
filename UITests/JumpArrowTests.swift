import XCTest

/// The floating Next arrow at the end of a story.
final class JumpArrowTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// The last tweets fit on one screen, so the last one never reaches the top. The arrow must still go at the end.
    @MainActor func testArrowHidesWhenThePageCannotScrollFurther() throws {
        let app = XCUIApplication.launched(["-UITestTweetsDisplay", "all"])
        app.openStory()
        let next = app.buttons["Next tweet"]
        for _ in 0..<8 where !next.exists { app.scrollPage(by: 0.3) }
        XCTAssertTrue(next.waitForExistence(timeout: 5), "The arrow should show among the tweets")
        for _ in 0..<40 {
            guard next.exists else { break }
            let before = app.tweetAuthorsOnScreen().map { "\($0.label) \($0.frame.minY)" }
            // XCTest's taps on this floating button don't register on the iPad simulator (touches sent through the
            // simulator do), so drag there. What's tested is the arrow at the end, not how the page got there.
            if UIDevice.current.userInterfaceIdiom == .pad { app.scrollPage(by: 0.3) } else { next.tap() }
            sleep(1)
            if next.exists {
                XCTAssertNotEqual(app.tweetAuthorsOnScreen().map { "\($0.label) \($0.frame.minY)" }, before, "The arrow shows but doesn't move the page")
            }
        }
        XCTAssertFalse(next.exists, "The arrow should go at the end of the page")
        let last = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '@bramoyelaran'")).firstMatch
        XCTAssertTrue(last.exists && last.frame.maxY < app.frame.height, "The last tweet should be on screen")
        attach(app, "arrow-at-end")

        app.scrollPage(by: -0.5)
        XCTAssertTrue(next.waitForExistence(timeout: 5), "The arrow should come back when there's more below")
    }
}
