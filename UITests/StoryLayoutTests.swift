import XCTest

/// The collapsible timeline and the Settings section order.
final class StoryLayoutTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// A 39-version timeline starts folded; opening it sticks for the next story opened.
    @MainActor func testLongTimelineStartsCollapsedAndRemembersChoice() throws {
        let app = launch(["-UITestLongTimeline"])
        openStory(app)
        let toggle = app.buttons["timeline-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.label, "Timeline, 39 versions")
        XCTAssertEqual(toggle.value as? String, "Collapsed")
        XCTAssertFalse(versionRow(app).exists, "A long timeline should start collapsed")
        let preview = app.buttons["timeline-preview"]
        XCTAssertTrue(preview.exists, "A folded timeline previews the previous version")
        XCTAssertTrue(preview.label.contains("Previous version"), preview.label)
        shot(app, "timeline-collapsed")

        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "Expanded")
        XCTAssertFalse(app.buttons["timeline-preview"].exists)
        XCTAssertTrue(versionRow(app).waitForExistence(timeout: 5))
        shot(app, "timeline-expanded")

        // Fold from the bottom of the list: the heading comes back on screen, folded.
        let fold = app.buttons["timeline-fold"]
        for _ in 0..<30 where !fold.isHittable { app.swipeUp() }
        XCTAssertTrue(fold.isHittable)
        shot(app, "timeline-fold-button")
        fold.tap()
        XCTAssertEqual(toggle.value as? String, "Collapsed")
        XCTAssertTrue(toggle.waitForHittable(timeout: 5), "Folding should scroll the heading back into view")
        sleep(1) // Folding scrolls a second time once the page settles, and a tap during that can be lost.
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "Expanded")

        goBack(app)
        openStory(app)
        XCTAssertTrue(app.buttons["timeline-toggle"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["timeline-toggle"].value as? String, "Expanded", "The choice should carry to the next story")
    }

    /// All Tweets puts each card in its own lazy row below the timeline; folding from the bottom still lands on the heading.
    @MainActor func testLongTimelineFoldsWithAllTweetsBelow() throws {
        let app = launch(["-UITestLongTimeline", "-UITestTweetsDisplay", "all"])
        openStory(app)
        let toggle = app.buttons["timeline-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()
        let fold = app.buttons["timeline-fold"]
        for _ in 0..<30 where !fold.isHittable { app.swipeUp() }
        fold.tap()
        XCTAssertTrue(toggle.waitForHittable(timeout: 5), "Folding should scroll the heading back into view")
        XCTAssertEqual(toggle.value as? String, "Collapsed")
    }

    /// A short timeline starts open and folds on tap.
    @MainActor func testShortTimelineFoldsOnTap() throws {
        let app = launch([])
        openStory(app)
        let toggle = app.buttons["timeline-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "Expanded")
        XCTAssertTrue(versionRow(app).exists)
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "Collapsed")
        XCTAssertFalse(versionRow(app).exists)
    }

    /// Dragging Tweets above Timeline in Settings puts the tweets first on the story page.
    @MainActor func testSectionOrderPutsTweetsFirst() throws {
        let app = launch(["-UITestLongTimeline"])
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let orderRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Section Order'")).firstMatch
        // Swipe the form itself: on iPad Settings is a sheet, and a swipe on the app can land outside it.
        let form = app.collectionViews.firstMatch
        // Slow swipes: a fast one on the short iPad sheet can carry the row past the top in one go.
        for _ in 0..<10 where !orderRow.isHittable { form.swipeUp(velocity: .slow) }
        for _ in 0..<4 where !orderRow.isHittable { form.swipeDown(velocity: .slow) }
        XCTAssertTrue(orderRow.isHittable)
        shot(app, "settings-story-page")
        orderRow.tap()
        XCTAssertTrue(app.navigationBars["Section Order"].waitForExistence(timeout: 5))

        let tweetsHandle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder Tweets'")).firstMatch
        let timelineHandle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder Timeline'")).firstMatch
        XCTAssertTrue(tweetsHandle.waitForExistence(timeout: 5))
        tweetsHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            // A slow drag that holds at the end: a quick one sometimes lets go before the list commits the move.
            .press(forDuration: 1.0, thenDragTo: timelineHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.0)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(1)
        XCTAssertLessThan(tweetsHandle.frame.minY, timelineHandle.frame.minY, "Tweets should now be first")
        XCTAssertTrue(app.buttons["Reset to Default"].isEnabled)
        shot(app, "section-order")

        app.navigationBars["Section Order"].buttons.firstMatch.tap()
        XCTAssertTrue(orderRow.waitForExistence(timeout: 5))
        XCTAssertEqual(orderRow.label.contains("Tweets, Timeline"), true, "Row should summarise the new order: \(orderRow.label)")
        app.buttons["Done"].firstMatch.tap()

        openStory(app)
        let tweetsHeading = app.buttons["tweets-toggle"]
        XCTAssertTrue(tweetsHeading.waitForExistence(timeout: 10))
        let toggle = app.buttons["timeline-toggle"]
        // The timeline sits below the key tweets, so scroll until it shows up.
        for _ in 0..<40 where !toggle.isHittable { app.swipeUp() }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertLessThan(tweetsHeading.frame.minY, toggle.frame.minY, "Tweets should come before the timeline")
    }

    /// Key Tweets: Show All opens every tweet for this story, Show Key Tweets goes back, the heading folds to a preview.
    @MainActor func testKeyTweetsShowAllAndFold() throws {
        let app = launch(["-UITestTweetsFirst", "-UITestManyTweets"])
        openStory(app)
        let showAll = app.buttons["tweets-show-all"]
        for _ in 0..<12 where !showAll.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(showAll.isHittable, "Key Tweets should end in Show All")
        XCTAssertTrue(showAll.label.contains("237"), "Show All should count every tweet: \(showAll.label)")
        let toggle = app.buttons["timeline-toggle"]
        for _ in 0..<3 where !toggle.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(toggle.isHittable, "The timeline should follow right after the key tweets")

        let toggleY = toggle.frame.minY
        // On a 13-inch iPad the whole section fits on one screen, so the heading is there to measure against.
        let tweetsHeading = app.buttons["tweets-toggle"]
        let headingY = tweetsHeading.exists && tweetsHeading.isHittable ? tweetsHeading.frame.minY : nil
        showAll.tap()
        let showKey = app.buttons["tweets-show-key"]
        // Show All opens in place: the page doesn't jump back up to the heading or down past the new tweets.
        sleep(1)
        if let headingY {
            XCTAssertEqual(tweetsHeading.frame.minY, headingY, accuracy: 2, "Show All shouldn't move the page")
        } else {
            XCTAssertFalse(showKey.isHittable, "Show All shouldn't scroll back up to the top of the tweets")
        }
        XCTAssertFalse(toggle.isHittable, "The timeline should move down below the new tweets (was at \(toggleY))")
        XCTAssertGreaterThan(app.descendants(matching: .any).matching(identifier: "arrow.up.right.square")
            .allElementsBoundByIndex.filter(\.isHittable).count, 0, "Tweets should fill the screen where Show All was")
        for _ in 0..<12 where !showKey.isHittable { app.swipeDown(velocity: .slow) }
        XCTAssertTrue(showKey.waitForHittable(timeout: 5))
        XCTAssertFalse(app.buttons["tweets-show-all"].exists)
        showKey.tap()
        XCTAssertTrue(app.buttons["tweets-show-all"].waitForExistence(timeout: 5))

        let heading = app.buttons["tweets-toggle"]
        for _ in 0..<12 where !heading.isHittable { app.swipeDown(velocity: .slow) }
        heading.tap()
        let preview = app.buttons["tweets-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5), "Folded tweets should show a preview")
        XCTAssertEqual(heading.value as? String, "Collapsed")
        XCTAssertFalse(app.buttons["tweets-show-all"].exists)
        preview.tap()
        XCTAssertTrue(app.buttons["tweets-show-all"].waitForExistence(timeout: 5))
    }

    /// A 660-tweet story: Show All brings the first 100, and the rest arrive one page per tap, never on their own.
    @MainActor func testBigStoryPagesOnTap() throws { try bigStory([], "light", toTheEnd: true) }
    @MainActor func testBigStoryScreenshotDark() throws { try bigStory(["-UITestDarkMode"], "dark", toTheEnd: false) }

    @MainActor private func bigStory(_ args: [String], _ mode: String, toTheEnd: Bool) throws {
        let app = launch(["-UITestTweetsFirst", "-UITestBigStory"] + args)
        openStory(app)
        let showAll = app.buttons["tweets-show-all"]
        for _ in 0..<12 where !showAll.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(showAll.label.contains("660"), "Show All should count every tweet: \(showAll.label)")
        sleep(1)
        // Key Tweets end: Show All, then the Timeline heading and the Next arrow (only open sections get a down chevron).
        shot(app, "\(mode)-big-0-show-all")
        showAll.tap()

        let more = app.buttons["tweets-load-more"]
        let progress = app.staticTexts["tweets-progress"]
        for _ in 0..<60 where !more.isHittable { app.swipeUp() }
        XCTAssertTrue(more.isHittable, "100 tweets should end in Show More")
        XCTAssertEqual(more.label, "Show 100 More")
        XCTAssertEqual(progress.label, "100 of 660 shown")
        // Sitting at the bottom must not pull the next page by itself.
        sleep(2)
        XCTAssertEqual(progress.label, "100 of 660 shown")
        sleep(1)
        shot(app, "\(mode)-big-1-show-more")
        guard toTheEnd else { return }

        // New cards land above the button and push it off screen, so scroll back down to it after each page.
        func nextPage() {
            more.tap()
            sleep(1)
            for _ in 0..<60 where !(more.isHittable && progress.exists) { app.swipeUp(velocity: .fast) }
        }
        nextPage()
        XCTAssertEqual(progress.label, "200 of 660 shown")
        XCTAssertEqual(more.label, "Show 100 More")
        for _ in 0..<4 { nextPage() }
        XCTAssertEqual(progress.label, "600 of 660 shown")
        XCTAssertEqual(more.label, "Show Last 60")
        sleep(1)
        shot(app, "\(mode)-big-2-show-last")
        more.tap()
        sleep(1)
        for _ in 0..<30 { app.swipeUp(velocity: .fast) }
        XCTAssertFalse(more.exists, "The button should go once every tweet is in")
        XCTAssertFalse(progress.exists)
    }

    /// Before and after screens for review: All Tweets (the 1.1 behaviour), Key Tweets, folded, and Settings.
    @MainActor func testKeyTweetsScreenshotsLight() throws { try keyTweetsScreenshots([], "light") }
    @MainActor func testKeyTweetsScreenshotsDark() throws { try keyTweetsScreenshots(["-UITestDarkMode"], "dark") }

    @MainActor private func keyTweetsScreenshots(_ args: [String], _ mode: String) throws {
        var app = launch(["-UITestTweetsFirst", "-UITestManyTweets", "-UITestTweetsDisplay", "all"] + args)
        openStory(app)
        bringNearTop(app.buttons["tweets-toggle"], in: app)
        shot(app, "\(mode)-1-all-tweets")
        app.terminate()

        app = launch(["-UITestTweetsFirst", "-UITestManyTweets"] + args)
        openStory(app)
        let keyHeading = app.buttons["tweets-toggle"]
        bringNearTop(keyHeading, in: app)
        shot(app, "\(mode)-2-key-tweets")
        bringNearTop(app.buttons["tweets-show-all"], in: app, band: 0.35...0.5)
        shot(app, "\(mode)-3-key-tweets-end")
        for _ in 0..<12 where !keyHeading.isHittable { app.swipeDown(velocity: .slow) }
        keyHeading.tap()
        sleep(1)
        shot(app, "\(mode)-4-collapsed")
        goBack(app)
        app.buttons["Settings"].firstMatch.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tweets'")).firstMatch
        let form = app.collectionViews.firstMatch
        for _ in 0..<10 where !row.isHittable { form.swipeUp(velocity: .slow) }
        for _ in 0..<4 where !row.isHittable { form.swipeDown(velocity: .slow) }
        row.tap()
        sleep(1)
        shot(app, "\(mode)-5-settings")
    }

    /// Screens for review, in light and dark: folded, open, and the Section Order screen.
    @MainActor func testStoryPageScreenshotsLight() throws { try storyPageScreenshots([], "light") }
    @MainActor func testStoryPageScreenshotsDark() throws { try storyPageScreenshots(["-UITestDarkMode"], "dark") }

    @MainActor private func storyPageScreenshots(_ args: [String], _ mode: String) throws {
        let app = launch(["-UITestLongTimeline"] + args)
        openStory(app)
        let toggle = app.buttons["timeline-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        for _ in 0..<6 where toggle.frame.minY > app.frame.height * 0.35 { app.swipeUp(velocity: .slow) }
        sleep(1)
        shot(app, "\(mode)-folded")
        toggle.tap()
        sleep(1)
        shot(app, "\(mode)-open")
        goBack(app)
        app.buttons["Settings"].firstMatch.tap()
        let orderRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Section Order'")).firstMatch
        let form = app.collectionViews.firstMatch
        for _ in 0..<10 where !orderRow.isHittable { form.swipeUp(velocity: .slow) }
        for _ in 0..<4 where !orderRow.isHittable { form.swipeDown(velocity: .slow) }
        sleep(1)
        shot(app, "\(mode)-settings")
        orderRow.tap()
        XCTAssertTrue(app.navigationBars["Section Order"].waitForExistence(timeout: 5))
        shot(app, "\(mode)-section-order")
    }

    // MARK: - Helpers

    @MainActor private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"] + args
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor private func openStory(_ app: XCUIApplication) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brightwell'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        // The story has loaded once its timeline or a tweet shows (the Next arrow stays hidden over the summary).
        let loaded = app.buttons.matching(NSPredicate(format: "identifier == 'timeline-toggle' OR label == 'Open on X'")).firstMatch
        if !loaded.waitForExistence(timeout: 10) { row.tap() }
        XCTAssertTrue(loaded.waitForExistence(timeout: 10))
    }

    /// An earlier version's row in the timeline.
    @MainActor private func versionRow(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lenders' AND identifier != 'timeline-preview'")).firstMatch
    }

    @MainActor private func goBack(_ app: XCUIApplication) {
        let back = app.navigationBars.firstMatch.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'BackButton' OR label == 'Back' OR label == 'Feed'")).firstMatch
        if back.exists { back.tap() }
        else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        }
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 5))
    }

    /// Scrolls up in short, momentum-free drags until `element`'s top sits in `band` (a fraction of the screen height),
    /// so screenshots frame it the same way every run. A plain swipe flings past it on a long page.
    /// If the page ends first (a tall iPad), the end of the page is as near the top as `element` can get.
    @MainActor private func bringNearTop(_ element: XCUIElement, in app: XCUIApplication,
                                         band: ClosedRange<CGFloat> = 0.18...0.36) {
        let height = app.frame.height
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75 - (band.upperBound - band.lowerBound)))
        var atEnd = false
        for _ in 0..<40 {
            if element.exists, element.frame.minY <= height * band.upperBound { break }
            let before = element.exists ? element.frame.minY : nil
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
            sleep(1)
            if let before, element.exists, abs(element.frame.minY - before) < 1 { atEnd = true; break }
        }
        XCTAssertTrue(element.exists && (band.contains(element.frame.minY / height) || (atEnd && element.isHittable)),
                      "\(element) should sit at \(band) of the screen, is at \(element.frame.minY / height)")
        sleep(1)
    }

    @MainActor private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
}

private extension XCUIElement {
    func waitForHittable(timeout: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end { if isHittable { return true }; Thread.sleep(forTimeInterval: 0.2) }
        return isHittable
    }
}
