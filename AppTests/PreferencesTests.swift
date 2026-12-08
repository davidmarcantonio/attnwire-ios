import Foundation
import SwiftData
import Testing
@testable import Attnwire

@MainActor
struct PreferencesTests {
    func context() throws -> ModelContext {
        ModelContext(try ModelContainer.app(inMemory: true))
    }

    @Test func preferencesDefaultsMatchSpec() {
        let v = PreferencesValues()
        #expect(v.defaultTab == .feed)
        #expect(v.favoriteTags.isEmpty && v.mutedTags.isEmpty)
        #expect(v.density == .compact)
        #expect(v.showTickers && v.openInReader && v.openXInApp && v.haptics && v.iCloudSync)
        #expect(v.markRead == .onOpen)
        #expect(v.font == .system && v.lineSpacing == .standard && v.textWidth == .readable)
        #expect(v.openLinksIn == .inApp)
        #expect(v.theme == .system && v.accent == .wireGreen && v.appIcon == .default)
        #expect(v.leadingSwipe == .save && v.trailingSwipe == .markRead)
    }

    @Test func preferencesRoundTripThroughRecord() throws {
        let ctx = try context()
        let prefs = Preferences(context: ctx, debounce: .zero)
        prefs.values.mutedTags = ["crypto"]
        prefs.values.theme = .sepia
        prefs.saveNow()
        let reloaded = Preferences(context: ctx, debounce: .zero)
        #expect(reloaded.values.mutedTags == ["crypto"])
        #expect(reloaded.values.theme == .sepia)
    }

    @Test func duplicatePreferenceRecordsNewestWins() throws {
        let ctx = try context()
        var old = PreferencesValues(); old.theme = .dark
        var new = PreferencesValues(); new.theme = .sepia
        ctx.insert(PreferencesRecord(values: old, updatedAt: .now.addingTimeInterval(-60)))
        ctx.insert(PreferencesRecord(values: new, updatedAt: .now))
        try ctx.save()
        #expect(Preferences(context: ctx, debounce: .zero).values.theme == .sepia)
    }

    @Test func preferencesSaveDebounced() async throws {
        let ctx = try context()
        let prefs = Preferences(context: ctx, debounce: .milliseconds(150))
        try await Task.sleep(for: .milliseconds(50)) // let the observer start
        prefs.values.haptics = false
        prefs.values.showTickers = false
        prefs.values.density = .comfortable
        try await Task.sleep(for: .milliseconds(500))
        #expect(prefs.saveCount == 1)
        #expect(Preferences(context: ctx, debounce: .zero).values.density == .comfortable)
    }

    @Test func storyPageDefaults() {
        let v = PreferencesValues()
        #expect(v.storySections == [.timeline, .tweets])
        #expect(v.timelineDisplay == .automatic)
    }

    @Test func automaticTimelineCollapsesLongChains() {
        let auto = PreferencesValues.TimelineDisplay.automatic
        #expect(auto.isExpanded(versions: 3))
        #expect(auto.isExpanded(versions: PreferencesValues.TimelineDisplay.automaticLimit))
        #expect(!auto.isExpanded(versions: PreferencesValues.TimelineDisplay.automaticLimit + 1))
        #expect(!auto.isExpanded(versions: 39))
        #expect(PreferencesValues.TimelineDisplay.expanded.isExpanded(versions: 39))
        #expect(!PreferencesValues.TimelineDisplay.collapsed.isExpanded(versions: 2))
    }

    @Test func storySectionOrderNormalizes() {
        typealias S = PreferencesValues.StorySection
        #expect(S.normalized(["tweets", "timeline"]) == [.tweets, .timeline])
        #expect(S.normalized(["tweets"]) == [.tweets, .timeline])                       // missing appended
        #expect(S.normalized(["tweets", "tweets", "timeline"]) == [.tweets, .timeline]) // duplicates dropped
        #expect(S.normalized(["comments", "tweets"]) == [.tweets, .timeline])           // unknown skipped
        #expect(S.normalized([]) == S.allCases)
    }

    @Test func storyPageSettingsRoundTripAndOldBlobsKeepDefaults() throws {
        let ctx = try context()
        let prefs = Preferences(context: ctx, debounce: .zero)
        prefs.values.storySections = [.tweets, .timeline]
        prefs.values.timelineDisplay = .collapsed
        prefs.saveNow()
        let reloaded = Preferences(context: ctx, debounce: .zero)
        #expect(reloaded.values.storySections == [.tweets, .timeline])
        #expect(reloaded.values.timelineDisplay == .collapsed)

        // A 1.1 blob has neither key; a newer one may name a section this build doesn't know.
        let old = try JSONDecoder().decode(PreferencesValues.self, from: Data(#"{"theme":"dark"}"#.utf8))
        #expect(old.theme == .dark && old.storySections == [.timeline, .tweets] && old.timelineDisplay == .automatic)
        let newer = try JSONDecoder().decode(PreferencesValues.self,
                                             from: Data(#"{"storySectionOrder":["comments","tweets","timeline"],"timelineDisplay":"peek"}"#.utf8))
        #expect(newer.storySections == [.tweets, .timeline])
        #expect(newer.timelineDisplay == .automatic)
    }

    @Test func tweetsDefaultToKeyTweetsWithPerStoryChoices() throws {
        var v = PreferencesValues()
        #expect(v.tweetsDisplay == .keyTweets)
        #expect(v.tweetsDisplay(story: "a") == .keyTweets)
        v.setTweets(story: "a", display: .all)
        v.setTweets(story: "b", display: .collapsed)
        v.setTweets(story: "a", display: .collapsed)
        #expect(v.tweetsDisplay(story: "a") == .collapsed)
        #expect(v.tweetChoices.map(\.story) == ["b", "a"]) // a choice moves to the end when changed
        v.tweetsDisplay = .all
        #expect(v.tweetsDisplay(story: "c") == .all)          // untouched stories follow the setting

        for i in 0..<(PreferencesValues.tweetChoiceLimit + 5) { v.setTweets(story: "s\(i)", display: .all) }
        #expect(v.tweetChoices.count == PreferencesValues.tweetChoiceLimit)
        #expect(v.tweetChoices.first?.story == "s5")

        // A 1.1.1 blob has no tweet keys; a newer one may name a mode this build doesn't know.
        let old = try JSONDecoder().decode(PreferencesValues.self, from: Data(#"{"timelineDisplay":"collapsed"}"#.utf8))
        #expect(old.tweetsDisplay == .keyTweets && old.tweetChoices.isEmpty && old.timelineDisplay == .collapsed)
        let newer = try JSONDecoder().decode(PreferencesValues.self, from: Data(#"{"tweetsDisplay":"lastHour"}"#.utf8))
        #expect(newer.tweetsDisplay == .keyTweets)
    }

    /// A newer app adds "comments". This build must not drop it when the reader reorders here.
    @Test func unknownSectionKeepsItsPlaceWhenReordering() {
        var v = PreferencesValues()
        v.storySectionOrder = ["tweets", "comments", "timeline"]
        #expect(v.storySections == [.tweets, .timeline])
        v.storySections = [.timeline, .tweets]
        #expect(v.storySectionOrder == ["timeline", "comments", "tweets"])
        // Back to this build's default order still keeps the unknown entry, since a newer device placed it.
        v.storySections = [.tweets, .timeline]
        #expect(v.storySectionOrder == ["tweets", "comments", "timeline"])
    }

    /// Readers who never reordered follow the default; a default order saved from Settings clears back to it.
    @Test func defaultOrderIsNotPinned() {
        var v = PreferencesValues()
        #expect(v.storySectionOrder.isEmpty)
        v.storySections = [.tweets, .timeline]
        #expect(v.storySectionOrder == ["tweets", "timeline"])
        v.storySections = [.timeline, .tweets]
        #expect(v.storySectionOrder.isEmpty)
    }

    @Test func mergingAppendsSectionsMissingFromTheSavedOrder() {
        typealias S = PreferencesValues.StorySection
        #expect(S.merging([.tweets, .timeline], into: []) == ["tweets", "timeline"])
        #expect(S.merging([.tweets, .timeline], into: ["x", "timeline"]) == ["x", "tweets", "timeline"])
        #expect(S.merging([.tweets, .timeline], into: ["timeline", "timeline", "y"]) == ["tweets", "y", "timeline"])
    }

    @Test func timelineFoldIsPerStoryAndFallsBackToTheSetting() {
        var v = PreferencesValues()
        #expect(!v.timelineExpanded(story: "hot", versions: 39))        // automatic: long starts folded
        v.setTimeline(story: "hot", expanded: true)
        #expect(v.timelineExpanded(story: "hot", versions: 39))
        #expect(!v.timelineExpanded(story: "other-hot", versions: 39))  // another story keeps the default
        v.setTimeline(story: "small", expanded: false)
        #expect(!v.timelineExpanded(story: "small", versions: 2))
        #expect(v.timelineExpanded(story: "other-small", versions: 2))
        v.setTimeline(story: "hot", expanded: false)
        #expect(v.timelineFolds.filter { $0.story == "hot" }.count == 1)
        #expect(v.timelineFolds.last?.story == "hot")                    // most recent last
    }

    @Test func timelineFoldsAreCapped() {
        var v = PreferencesValues()
        let limit = PreferencesValues.timelineFoldLimit
        for i in 0..<(limit + 5) { v.setTimeline(story: "s\(i)", expanded: true) }
        #expect(v.timelineFolds.count == limit)
        #expect(v.timelineFolds.first?.story == "s5")
        #expect(!v.timelineExpanded(story: "s0", versions: 39))         // dropped, back to the default
    }

    @Test func timelineFoldsRoundTrip() throws {
        let ctx = try context()
        let prefs = Preferences(context: ctx, debounce: .zero)
        prefs.values.setTimeline(story: "hot", expanded: true)
        prefs.saveNow()
        #expect(Preferences(context: ctx, debounce: .zero).values.timelineExpanded(story: "hot", versions: 39))
    }

    @Test func markReadIsIdempotent() throws {
        let ctx = try context()
        ReadStore.markRead("a", in: ctx)
        ReadStore.markRead("a", in: ctx)
        #expect(ReadStore.isRead("a", in: ctx))
        #expect(!ReadStore.isRead("b", in: ctx))
        #expect(try ctx.fetchCount(FetchDescriptor<ReadMark>()) == 1)
    }

    @Test func savedStoryDedupesBySlug() throws {
        let ctx = try context()
        SavedStoryStore.save(slug: "a", title: "A", snapshot: nil, in: ctx)
        SavedStoryStore.save(slug: "a", title: "A", snapshot: nil, in: ctx)
        #expect(try ctx.fetchCount(FetchDescriptor<SavedStory>()) == 1)
        #expect(SavedStoryStore.isSaved("a", in: ctx))
    }
}
