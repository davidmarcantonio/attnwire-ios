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
        try openFromSettings("Privacy Policy", "settings-reader")
    }

    /// HuggingNews's own pages aren't articles, so they open without Reader. They must still open from a sheet.
    @MainActor func testHuggingNewsLinksInSettingsOpenInTheApp() throws {
        try openFromSettings("HuggingNews Privacy Policy", "settings-huggingnews-privacy")
        try openFromSettings("Stories from HuggingNews", "settings-huggingnews-site")
    }

    @MainActor private func openFromSettings(_ label: String, _ name: String) throws {
        let app = XCUIApplication.launched()
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let link = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        let form = app.collectionViews.firstMatch
        for _ in 0..<14 where !(link.exists && link.isHittable) { form.swipeUp(velocity: .slow) }
        link.tap()
        assertReader(app, name)
    }
}
