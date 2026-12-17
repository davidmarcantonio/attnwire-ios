import XCTest

/// Article links tapped inside a sheet open in Reader on top of it.
final class LinkSheetTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// A story opened from a widget or Shortcut sits in a sheet of its own.
    @MainActor func testArticleLinkInALinkedStoryOpensInTheApp() throws {
        let app = XCUIApplication.launched(["-UITestTweetsFirst", "-UITestArticleLink"])
        app.open(URL(string: "attnwire://story/brightwell-bank-sells-300m-halcyon-cloud-ai-loan-at-85-cents-as-lenders-5cbddb24")!)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10), "The story should open in a sheet")
        let link = app.links["https://example.com/article"].firstMatch
        for _ in 0..<8 where !(link.exists && link.isHittable) { app.scrollPage(by: 0.3) }
        link.tap()
        assertReader(app, "linked-story-reader")
    }

    @MainActor func testPrivacyPolicyInSettingsOpensInTheApp() throws {
        let app = XCUIApplication.launched()
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let link = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Privacy Policy'")).firstMatch
        let form = app.collectionViews.firstMatch
        for _ in 0..<14 where !(link.exists && link.isHittable) { form.swipeUp(velocity: .slow) }
        link.tap()
        assertReader(app, "settings-reader")
    }

    /// Safari's in-app view, whether or not the page itself loads.
    @MainActor private func assertReader(_ app: XCUIApplication, _ name: String) {
        sleep(4)
        attach(app, name)
        XCTAssertEqual(app.state, .runningForeground, "The link should stay in the app")
        let safariView = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier IN {'SFSafariView', 'BrowserView?WebViewProcessID', 'OpenInSafariButton', 'URL'} OR label IN {'Open in Safari', 'Address'}")).firstMatch
        if !safariView.waitForExistence(timeout: 10) { print(app.debugDescription); XCTFail("Safari's in-app view should open") }
    }
}
