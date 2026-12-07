import XCTest

final class TabsFlowTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor func testTLDRTrendingSearch() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))

        app.buttons["TL;DR"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Quillon AI countersues'")).firstMatch.waitForExistence(timeout: 10))
        snapshot(app, "tldr")

        app.buttons["Trending"].firstMatch.tap()
        let lumora = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1, Lumora' OR label BEGINSWITH 'Lumora'")).firstMatch
        XCTAssertTrue(lumora.waitForExistence(timeout: 10))
        snapshot(app, "trending")
        lumora.tap()
        XCTAssertTrue(app.navigationBars["Lumora"].waitForExistence(timeout: 10))
        snapshot(app, "trending-lumora")

        app.buttons["Search"].firstMatch.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("meridian")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Meridian'")).firstMatch.waitForExistence(timeout: 10))
        snapshot(app, "search")
    }

    @MainActor private func snapshot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
