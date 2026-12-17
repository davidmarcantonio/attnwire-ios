import XCTest

/// Shared steps for the story and feed tests.
extension XCUIApplication {
    @MainActor static func launched(_ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"] + args
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor func feedRow(_ title: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    /// Opens a story from the feed. The feed can still be settling on first launch and swallow the tap, so it retries once.
    @MainActor func openStory(_ title: String = "Brightwell") {
        let row = feedRow(title)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        if !navigationBars.buttons["BackButton"].waitForExistence(timeout: 5), row.isHittable { row.tap() }
        XCTAssertTrue(navigationBars.buttons["BackButton"].waitForExistence(timeout: 10), "The story should open")
    }

    @MainActor func goBackToFeed() {
        navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(navigationBars["Feed"].waitForExistence(timeout: 5))
    }

    /// Tweet author lines ("Name, @handle, …") with their top edge between the bars, top to bottom.
    @MainActor func tweetAuthorsOnScreen() -> [(label: String, frame: CGRect)] {
        let top = navigationBars.firstMatch.frame.maxY, bottom = frame.height * 0.85
        return descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '@' AND label CONTAINS ' ago'"))
            .allElementsBoundByIndex
            .map { ($0.label, $0.frame) }
            .filter { $0.1.minY > top && $0.1.minY < bottom }
            .sorted { $0.1.minY < $1.1.minY }
    }

    /// A drag with no fling, so it lands in the same place every run. Positive `by` moves down the page.
    @MainActor func scrollPage(by fraction: CGFloat) {
        let x = 0.5, middle = 0.5
        coordinate(withNormalizedOffset: CGVector(dx: x, dy: middle + fraction / 2))
            .press(forDuration: 0.05, thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: x, dy: middle - fraction / 2)),
                   withVelocity: .default, thenHoldForDuration: 0.2)
    }
}

extension XCTestCase {
    @MainActor func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    /// Safari's in-app view, whether or not the page itself loads.
    @MainActor func assertReader(_ app: XCUIApplication, _ name: String) {
        sleep(4)
        attach(app, name)
        XCTAssertEqual(app.state, .runningForeground, "The link should stay in the app")
        let safariView = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier IN {'SFSafariView', 'BrowserView?WebViewProcessID', 'OpenInSafariButton', 'URL'} OR label IN {'Open in Safari', 'Address'}")).firstMatch
        if !safariView.waitForExistence(timeout: 10) { print(app.debugDescription); XCTFail("Safari's in-app view should open") }
    }
}
