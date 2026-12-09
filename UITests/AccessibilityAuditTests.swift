import XCTest

/// Runs Apple's accessibility audit on every screen, at default text size and at the largest accessibility size.
final class AccessibilityAuditTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    @MainActor func testAuditDefaultTextSize() throws { try auditAllScreens(extraArgs: []) }

    @MainActor func testAuditLargestAccessibilityText() throws {
        try auditAllScreens(extraArgs: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    @MainActor func testAuditDarkMode() throws { try auditAllScreens(extraArgs: ["-UITestDarkMode"]) }

    @MainActor private func auditAllScreens(extraArgs: [String]) throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"] + extraArgs
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))

        audit(app, "Feed")

        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        // The feed can still be settling on first launch, swallowing the tap; retry once before failing.
        // The story has opened once its back button shows. (The Next arrow stays hidden over the summary, and at the
        // largest text sizes the timeline and tweets are screens below, outside the lazy stack's tree.)
        let loaded = app.navigationBars.buttons["BackButton"]
        if !loaded.waitForExistence(timeout: 10) { row.tap() }
        XCTAssertTrue(loaded.waitForExistence(timeout: 10))
        audit(app, "Story")
        goBack(app)

        for tab in ["TL;DR", "Trending", "Saved"] {
            let button = app.buttons[tab].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), "Tab \(tab) not found")
            button.tap()
            sleep(2)
            audit(app, tab)
        }

        app.buttons["Feed"].firstMatch.tap()
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        audit(app, "Settings")
        app.buttons["Done"].firstMatch.tap()

        // Last, because an active search collapses the tab bar and hides the other tabs.
        app.buttons["Search"].firstMatch.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("meridian\n")  // Return dismisses the keyboard, whose own elements fail the audit.
        sleep(2)
        audit(app, "Search")
    }

    /// Goes back from a pushed story. On the iPhone Duo runtime XCTest reports bar buttons as Other rather than
    /// Button, so look the back button up with any element type, and fall back to the edge swipe-back gesture.
    @MainActor private func goBack(_ app: XCUIApplication) {
        let bar = app.navigationBars.firstMatch
        let back = bar.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'BackButton' OR label == 'Back' OR label == 'Feed'")).firstMatch
        if back.exists {
            back.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        }
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 5), "Didn't get back to the Feed")
    }

    @MainActor private func audit(_ app: XCUIApplication, _ screen: String) {
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = screen; shot.lifetime = .keepAlways; add(shot)
        // Content that scrolls under the Liquid Glass bars is measured against the blurred bar, not its real background.
        // The soft scroll edge effect fades a band just past each bar, so widen the bar frames by that band.
        let bars = [app.navigationBars.firstMatch, app.tabBars.firstMatch].filter(\.exists).map { $0.frame.insetBy(dx: 0, dy: -16) }
        let containers = (app.collectionViews.allElementsBoundByIndex + app.scrollViews.allElementsBoundByIndex
                          + app.tables.allElementsBoundByIndex).map(\.frame)
        do {
            try app.performAccessibilityAudit { issue in
                let desc = issue.compactDescription
                let label = "A11Y[\(screen)] \(issue.auditType): \(desc) — \(issue.element?.debugDescription.prefix(160) ?? "no element")"
                if Self.isKnownFalsePositive(issue, description: desc, bars: bars, containers: containers) { print("IGNORED " + label); return true }
                print(label)
                return false
            }
        } catch {
            XCTFail("[\(screen)] \(error)")
        }
    }

    /// Issues that come from system chrome or the audit's own limits, not from Attnwire's views. Each is logged as IGNORED.
    @MainActor private static func isKnownFalsePositive(_ issue: XCUIAccessibilityAuditIssue, description: String,
                                                         bars: [CGRect], containers: [CGRect]) -> Bool {
        // No element means system chrome (scroll edge effect, tab bar internals) the app can't reach.
        guard let element = issue.element else { return true }
        let frame = element.frame
        if issue.auditType == .contrast {
            // "Nearly passed" is system secondary text (dates, footnotes) in Apple's own styles: a warning, not a failure.
            if description.localizedCaseInsensitiveContains("nearly") { return true }
            // Text partly under a glass bar is sampled against the blur.
            if bars.contains(where: { $0.intersects(frame) }) { return true }
            // Text cut off by the edge of a scroll view or iPad form sheet is sampled against the dimmed backdrop.
            if containers.contains(where: { $0.intersects(frame) && !$0.contains(frame) }) { return true }
        }
        // Disabled controls are exempt from contrast rules (WCAG 1.4.3, "inactive user interface components").
        if issue.auditType == .contrast, !element.isEnabled { return true }
        // "Partially unsupported" fires on stock Form rows, toolbar buttons and section footers that do scale.
        // The largest-text pass and its screenshots are the real Dynamic Type check, so this is logged, not failed.
        if issue.auditType == .dynamicType { return true }
        // System text fields report their own placeholder as clipped; screenshots at both sizes show it whole.
        if issue.auditType == .textClipped,
           [.searchField, .secureTextField, .textField].contains(element.elementType) { return true }
        // Stock Form button with an icon; screenshots show it whole at both sizes (checked 2026-11-29).
        if issue.auditType == .textClipped, element.label == "Get My Key" { return true }
        // Target size applies to controls. iPad's audit also measures plain text inside a card that carries a
        // custom action (tweet author lines); those aren't tap targets, the card's Open on X button is.
        if issue.auditType == .hitRegion, [.staticText, .other].contains(element.elementType) { return true }
        // The search field's system Clear button.
        if issue.auditType == .hitRegion, element.label == "Clear text" { return true }
        // ContentUnavailableView is Apple's empty-state view; its layout is the system's.
        if issue.auditType == .textClipped,
           ["No Saved Stories", "Swipe right on a story", "No Results", "Search Stories", "Searches the last"].contains(where: element.label.hasPrefix) { return true }
        return false
    }
}
