import XCTest

/// Swiping left and right on a story page to move through the feed's stories.
final class SwipeStoriesTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// The page, and what Save stores, must both be the story swiped to.
    @MainActor func testSwipeLeftShowsAndSavesTheNextStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory()
        assertHeadline(app, "Brightwell Bank Sells")
        swipe(app, .left)
        assertHeadline(app, "Oriel Systems Benchmarks")
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10), "The story swiped to should load")
        attach(app, "swiped-to-next")

        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Remove from Saved"].waitForExistence(timeout: 5))
        app.buttons["Saved"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Saved"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.feedRow("Oriel Systems Benchmarks").waitForExistence(timeout: 5), "Save should keep the story on screen")
        XCTAssertFalse(app.feedRow("Brightwell").exists)
    }

    @MainActor func testSwipeRightShowsThePreviousStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory("Tessera")
        assertHeadline(app, "Tessera Labs Market Cap")
        swipe(app, .right)
        assertHeadline(app, "Oriel Systems Benchmarks")
        swipe(app, .right)
        assertHeadline(app, "Brightwell Bank Sells")
        swipe(app, .left)
        assertHeadline(app, "Oriel Systems Benchmarks")
    }

    /// There's nothing before the first story, so a right swipe is the usual swipe back.
    @MainActor func testRightSwipeOnTheFirstStoryReturnsToTheFeed() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory()
        assertHeadline(app, "Brightwell Bank Sells")
        swipe(app, .right)
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 5), "A right swipe on the first story should go back")
    }

    /// Swiping back to the first story and then once more leaves the story page.
    @MainActor func testRightSwipeReturnsToTheFeedAfterComingBackToTheFirstStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory("Oriel")
        assertHeadline(app, "Oriel Systems Benchmarks")
        swipe(app, .right)
        assertHeadline(app, "Brightwell Bank Sells")
        XCTAssertFalse(app.navigationBars["Feed"].exists)
        swipe(app, .right)
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 5), "The second swipe should leave the story page")
    }

    /// On a later story a right swipe pages, so the left edge is the way back.
    @MainActor func testLeftEdgeSwipeOnALaterStoryReturnsToTheFeed() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory("Tessera")
        assertHeadline(app, "Tessera Labs Market Cap")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.6))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.6)),
                   withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 5), "The left edge should go back to the feed")
    }

    @MainActor func testScrollingThePageKeepsTheStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory("Oriel")
        assertHeadline(app, "Oriel Systems Benchmarks")
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        let before = headline(app, "Oriel Systems Benchmarks").frame.minY
        app.scrollPage(by: 0.3)
        // A drag that wanders sideways on its way up the page is still a scroll.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.7))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)),
                   withVelocity: .default, thenHoldForDuration: 0.2)
        let title = headline(app, "Oriel Systems Benchmarks")
        XCTAssertTrue(!title.exists || title.frame.minY < before - 100, "The page should have scrolled")
        for _ in 0..<3 { app.scrollPage(by: -0.5) }
        assertHeadline(app, "Oriel Systems Benchmarks")
        XCTAssertFalse(app.navigationBars["Feed"].exists)
    }

    /// Opening the fifth story must show the fifth, with the fourth and sixth either side of it.
    @MainActor func testOpeningAStoryMidListShowsThatStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory("Kestrel")
        assertHeadline(app, "Kestrel Robotics Releases")
        attach(app, "opened-mid-list")
        swipe(app, .left)
        assertHeadline(app, "Ember Neural Open-Sources")
        swipe(app, .right)
        swipe(app, .right)
        assertHeadline(app, "Quillon AI Hires")
    }

    /// A story is read once the reader lands on it. The page waiting beside it is not.
    @MainActor func testOnlyStoriesLandedOnAreMarkedRead() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory()
        assertHeadline(app, "Brightwell Bank Sells")
        swipe(app, .left)
        assertHeadline(app, "Oriel Systems Benchmarks")
        app.goBackToFeed()
        XCTAssertTrue(app.feedRow("Brightwell").label.hasSuffix(". Read"))
        XCTAssertTrue(app.feedRow("Oriel").label.hasSuffix(". Read"), "The story swiped to should be read")
        XCTAssertFalse(app.feedRow("Tessera").label.hasSuffix(". Read"), "The next page was only waiting off screen")
    }

    /// Going back after swiping well down the list shows the list at the story last read.
    @MainActor func testFeedFollowsTheStoryPage() throws {
        let app = XCUIApplication.launched(["-UITestEachStory", "-UITestMarkReadOnScroll"])
        app.openStory()
        let titles = ["Oriel Systems", "Tessera Labs Market", "Quillon AI Hires", "Kestrel Robotics Releases", "Ember Neural Open",
                      "Orbital Thread Open", "Larkspur Fabric", "Ember Neural Hires", "Kestrel Robotics Says",
                      "Tessera Labs Raises", "Orbital Thread Pauses"]
        for title in titles {
            swipe(app, .left)
            assertHeadline(app, title)
        }
        app.goBackToFeed()
        sleep(1)
        attach(app, "feed-after-swiping")
        let row = app.feedRow("Orbital Thread Pauses")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.isHittable, "The row for the story last read should be on screen")
        XCTAssertGreaterThan(row.frame.minY, app.navigationBars.firstMatch.frame.maxY - 1)
        XCTAssertLessThan(row.frame.maxY, app.frame.height)
        // The list moved by itself, so with Mark as Read on scrolling past nothing counts as scrolled past.
        let read = app.buttons.matching(NSPredicate(format: "label ENDSWITH '. Read'")).count
        XCTAssertEqual(read, 0, "Rows the list jumped over aren't read")
    }

    /// The list follows on every visit, also when the reader ends on the story they ended on last time.
    @MainActor func testFeedFollowsAgainOnASecondVisit() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        let row = app.feedRow("Orbital Thread Pauses")
        for visit in 1...2 {
            app.openStory()
            // J is Next Story: quicker than eleven swipes, and it moves the same pager.
            for _ in 0..<11 { app.typeKey("j", modifierFlags: []) }
            assertHeadline(app, "Orbital Thread Pauses")
            app.goBackToFeed()
            sleep(1)
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            XCTAssertTrue(row.isHittable, "Visit \(visit): the row for the story last read should be on screen")
            for _ in 0..<4 { app.scrollPage(by: -0.6) }
            XCTAssertTrue(app.feedRow("Brightwell").isHittable)
        }
    }

    /// A page pushed on top of a later story (an older version from its timeline) has no pages of its own, so the
    /// swipe back from anywhere works there, and the story underneath still pages afterwards.
    @MainActor func testSwipeBackWorksOnAPageOpenedFromALaterStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        app.openStory()
        swipe(app, .left)
        assertHeadline(app, "Oriel Systems Benchmarks")
        let version = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lenders Market'")).firstMatch
        XCTAssertTrue(version.waitForExistence(timeout: 10))
        app.scrollPage(by: 0.4)
        version.tap()
        // The fixture answers an unknown slug with its one story, so the version's page is headed Brightwell.
        assertHeadline(app, "Brightwell Bank Sells")
        XCTAssertFalse(headline(app, "Oriel Systems Benchmarks").exists)
        swipe(app, .right)
        XCTAssertTrue(headline(app, "Oriel Systems Benchmarks").waitForExistence(timeout: 5),
                      "A right swipe should go back to the story underneath")
        XCTAssertFalse(app.navigationBars["Feed"].exists)
        swipe(app, .right)
        assertHeadline(app, "Brightwell Bank Sells")
        XCTAssertFalse(headline(app, "Oriel Systems Benchmarks").exists, "The story underneath should still page")
        XCTAssertFalse(app.navigationBars["Feed"].exists)
    }

    /// Turning the phone must leave the same story on the page, squarely, with its neighbours still either side.
    @MainActor func testRotatingKeepsTheStory() throws {
        let app = XCUIApplication.launched(["-UITestEachStory"])
        defer { XCUIDevice.shared.orientation = .portrait }
        app.openStory("Kestrel")
        swipe(app, .left)
        assertHeadline(app, "Ember Neural Open-Sources")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        assertHeadline(app, "Ember Neural Open-Sources")
        attach(app, "landscape")
        swipe(app, .left)
        assertHeadline(app, "Orbital Thread Open-Sources")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        assertHeadline(app, "Orbital Thread Open-Sources")
        swipe(app, .right)
        assertHeadline(app, "Ember Neural Open-Sources")
    }

    // MARK: - Steps

    private enum Direction { case left, right }

    /// A quick drag across the page, starting clear of the screen's edges. The swipe back only completes past half
    /// the width (a test's drag slows down before it lets go), so the drag to the right is a long one.
    @MainActor private func swipe(_ app: XCUIApplication, _ direction: Direction) {
        let from = direction == .left ? 0.85 : 0.15, to = direction == .left ? 0.3 : 0.95
        app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.6))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.6)),
                   withVelocity: .fast, thenHoldForDuration: 0)
        sleep(1)
    }

    @MainActor private func headline(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    /// The title at the top of the page; the same title may also be a row in the timeline further down.
    @MainActor private func assertHeadline(_ app: XCUIApplication, _ title: String, line: UInt = #line) {
        let heading = headline(app, title)
        XCTAssertTrue(heading.waitForExistence(timeout: 10), "\(title) should be showing", line: line)
        XCTAssertLessThan(heading.frame.minY, app.frame.height * 0.25, "\(title) should be the headline", line: line)
        XCTAssertGreaterThanOrEqual(heading.frame.minX, 0, "\(title) should be on screen", line: line)
        XCTAssertLessThan(heading.frame.maxX, app.frame.width + 1, "\(title) should be on screen", line: line)
    }
}
