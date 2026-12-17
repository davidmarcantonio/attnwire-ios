import XCTest

/// The story page at the largest text size.
final class LargeTextLayoutTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testAttentionStripStaysOnScreen() throws {
        let app = XCUIApplication.launched(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        app.openStory()
        let count = app.descendants(matching: .any).matching(NSPredicate(format: "label == '17 tweets'")).firstMatch
        let tickers = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Tickers:'")).firstMatch
        for _ in 0..<6 where !(tickers.exists && tickers.frame.maxY < app.frame.height * 0.85) { app.scrollPage(by: 0.3) }
        attach(app, "ax5-strip")
        for (name, element) in [("The tweet count", count), ("The tickers", tickers)] {
            XCTAssertTrue(element.exists, "\(name) should be on the page")
            XCTAssertGreaterThanOrEqual(element.frame.minX, 16, name)
            XCTAssertLessThanOrEqual(element.frame.maxX, app.frame.width - 16, "\(name) should stay inside the page margin")
        }
    }
}
