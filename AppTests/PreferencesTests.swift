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
