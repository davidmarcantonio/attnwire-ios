import XCTest

/// Mark as Read set to scrolling past.
final class MarkReadOnScrollTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testOpeningAStoryLeavesTheOtherRowsUnread() throws {
        let app = XCUIApplication.launched(["-UITestMarkReadOnScroll"])
        app.openStory("Oriel")
        sleep(1)
        app.goBackToFeed()
        sleep(1)
        attach(app, "back-from-story")
        XCTAssertEqual(readRows(app), [], "Nothing was scrolled past")
    }

    @MainActor func testSwitchingTabsLeavesRowsUnread() throws {
        let app = XCUIApplication.launched(["-UITestMarkReadOnScroll"])
        XCTAssertTrue(app.feedRow("Brightwell").waitForExistence(timeout: 10))
        app.buttons["Trending"].firstMatch.tap()
        sleep(2)
        app.buttons["Feed"].firstMatch.tap()
        sleep(1)
        XCTAssertEqual(readRows(app), [], "Nothing was scrolled past")
    }

    /// Rows that leave over the top are read; rows that leave at the bottom on the way back up aren't.
    @MainActor func testOnlyRowsThatLeaveOverTheTopAreRead() throws {
        let app = XCUIApplication.launched(["-UITestMarkReadOnScroll"])
        XCTAssertTrue(app.feedRow("Brightwell").waitForExistence(timeout: 10))
        for _ in 0..<3 { app.scrollPage(by: 0.5) }
        sleep(1)
        let lowest = try XCTUnwrap(rows(app).last { $0.frame.maxY < app.frame.height * 0.85 }).label
        XCTAssertFalse(lowest.hasSuffix(". Read"))
        for _ in 0..<5 { app.scrollPage(by: -0.5) }
        sleep(1)
        XCTAssertTrue(app.feedRow("Brightwell").label.hasSuffix(". Read"), "A row scrolled past should be read")
        attach(app, "back-at-top")
        for _ in 0..<3 { app.scrollPage(by: 0.5) }
        sleep(1)
        let again = try XCTUnwrap(rows(app).first { $0.label.hasPrefix(lowest) })
        XCTAssertEqual(again.label, lowest, "A row that was never passed should stay unread")
    }

    @MainActor private func rows(_ app: XCUIApplication) -> [(label: String, frame: CGRect)] {
        app.buttons.matching(NSPredicate(format: "label MATCHES '.*[0-9]+ tweets?(\\. Read)?'")).allElementsBoundByIndex
            .map { ($0.label, $0.frame) }.sorted { $0.1.minY < $1.1.minY }
    }
    @MainActor private func readRows(_ app: XCUIApplication) -> [String] {
        let all = rows(app).map(\.label)
        XCTAssertFalse(all.isEmpty)
        return all.filter { $0.hasSuffix(". Read") }
    }
}
