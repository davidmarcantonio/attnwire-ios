import XCTest

/// Favorite topics: sidebar shortcuts where there's a sidebar, filter chips above the Feed elsewhere.
final class TopicShortcutsTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor private func launch(_ topics: String, dark: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI", "-UITestFavoriteTopics", topics] + (dark ? ["-UITestDarkMode"] : [])
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor func testSidebarTopicsOnIPad() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch("ai-compute-chips,business")
        try skipUnlessSidebar(app, true)
        let chips = sidebarItem(app, "Compute & Chips")
        if !chips.waitForExistence(timeout: 3) { showSidebar(app) }
        XCTAssertTrue(chips.waitForExistence(timeout: 5), "Topic missing from the sidebar")
        XCTAssertTrue(sidebarItem(app, "Business").exists)
        snapshot(app, "ipad-sidebar-topics")

        chips.tap()
        XCTAssertTrue(app.navigationBars["Compute & Chips"].waitForExistence(timeout: 10))
        XCTAssertTrue(hasToolbarItem(app, "Remove from Favorites"), "Pin button missing on the topic feed")
        snapshot(app, "ipad-topic-feed")

        // Add one from the sidebar's Add Topics page; it appears in the sidebar right away.
        sidebarItem(app, "Add Topics").tap()
        let robotics = app.buttons["Robotics"].firstMatch
        for _ in 0..<8 where !robotics.isHittable { app.swipeUp() }
        robotics.tap()
        XCTAssertTrue(sidebarItem(app, "Robotics").waitForExistence(timeout: 5), "Added topic not in the sidebar")
        snapshot(app, "ipad-add-topics")
    }

    @MainActor func testSidebarTopicsOnIPadDarkMode() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch("ai-agents-coding,ai-compute-chips,robotics", dark: true)
        try skipUnlessSidebar(app, true)
        let item = sidebarItem(app, "Agents & Coding")
        if !item.waitForExistence(timeout: 3) { showSidebar(app) }
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        snapshot(app, "ipad-sidebar-topics-dark")
    }

    @MainActor func testTopicChipsFilterTheFeedOnIPhone() throws {
        let app = launch("ai-compute-chips,business")
        try skipUnlessSidebar(app, false)
        let chip = app.buttons["Compute & Chips"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "Topic chip missing above the feed")
        XCTAssertFalse(chip.isSelected)
        chip.tap()
        XCTAssertTrue(chip.isSelected)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Filtered'")).firstMatch.waitForExistence(timeout: 5))
        snapshot(app, "iphone-topic-chips")
        chip.tap()
        XCTAssertFalse(chip.isSelected)
    }

    /// Mirrors `SidebarLayout`: the sidebar (and its Topics section) shows in regular width on iPad and Mac;
    /// otherwise (any iPhone, including an unfolded iPhone Duo, or a narrow iPad window) the Feed shows chips.
    @MainActor private func skipUnlessSidebar(_ app: XCUIApplication, _ wanted: Bool) throws {
        let hasSidebar = app.windows.firstMatch.horizontalSizeClass == .regular
            && UIDevice.current.userInterfaceIdiom != .phone
        try XCTSkipUnless(hasSidebar == wanted, wanted ? "Needs the sidebar layout" : "Needs the chips layout")
    }

    /// A toolbar item by label, of any element type (the iPhone Duo runtime reports bar buttons as Other),
    /// looking in the navigation bar's overflow menu when a narrow bar has collapsed it there.
    @MainActor private func hasToolbarItem(_ app: XCUIApplication, _ label: String) -> Bool {
        let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        if item.waitForExistence(timeout: 3) { return true }
        let overflow = app.navigationBars.firstMatch.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'More' OR identifier == 'ellipsis'")).firstMatch
        guard overflow.exists else { return false }
        overflow.tap()
        let found = item.waitForExistence(timeout: 3)
        // Close the menu by tapping the bar's title area, outside the menu that drops below the bar.
        app.navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        return found
    }

    @MainActor private func sidebarItem(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
            .matching(NSPredicate(format: "elementType == %d OR elementType == %d OR elementType == %d",
                                  XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.cell.rawValue,
                                  XCUIElement.ElementType.staticText.rawValue)).firstMatch
    }

    @MainActor private func showSidebar(_ app: XCUIApplication) {
        for name in ["Show Sidebar", "Sidebar", "ToggleSidebar"] where app.buttons[name].firstMatch.exists {
            app.buttons[name].firstMatch.tap(); return
        }
    }

    @MainActor private func snapshot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())  // app.screenshot() clips landscape iPad captures
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
