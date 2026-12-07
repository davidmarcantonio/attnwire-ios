import Foundation
import SwiftData
import Testing
@testable import Attnwire

@MainActor
struct SavedTests {
    @Test func saveThenUnsave() throws {
        let ctx = ModelContext(try ModelContainer.app(inMemory: true))
        SavedStoryStore.save(slug: "a", title: "A", snapshot: nil, in: ctx)
        #expect(SavedStoryStore.isSaved("a", in: ctx))
        SavedStoryStore.remove("a", in: ctx)
        #expect(!SavedStoryStore.isSaved("a", in: ctx))
    }

    @Test func savingAgainAddsSnapshotWithoutDuplicating() throws {
        let ctx = ModelContext(try ModelContainer.app(inMemory: true))
        SavedStoryStore.save(slug: "a", title: "A", snapshot: nil, in: ctx)
        SavedStoryStore.save(slug: "a", title: "A2", snapshot: try fixtureData("story"), in: ctx)
        let all = try ctx.fetch(FetchDescriptor<SavedStory>())
        #expect(all.count == 1)
        #expect(all.first?.summary != nil)
        #expect(all.first?.title == "A2")
    }

    @Test func markAllReadAddsOnlyMissingMarksAndUndoRemovesThem() throws {
        let ctx = ModelContext(try ModelContainer.app(inMemory: true))
        ReadStore.markRead("a", in: ctx)
        let added = ReadStore.markAllRead(["a", "b", "c", "b"], in: ctx)
        #expect(added == ["b", "c"])
        #expect(try ctx.fetchCount(FetchDescriptor<ReadMark>()) == 3)
        ReadStore.unmark(added, in: ctx)
        #expect(ReadStore.isRead("a", in: ctx))
        #expect(!ReadStore.isRead("b", in: ctx))
        #expect(ReadStore.markAllRead(["a"], in: ctx).isEmpty)
    }

    @Test func readPositionRestores() throws {
        let ctx = ModelContext(try ModelContainer.app(inMemory: true))
        ReadingPositionStore.save(slug: "a", section: "tweets", anchorID: "t3", in: ctx)
        ReadingPositionStore.save(slug: "a", section: "tweets", anchorID: "t9", in: ctx)
        let p = try #require(ReadingPositionStore.load("a", in: ctx))
        #expect(p.anchorID == "t9")
        #expect(try ctx.fetchCount(FetchDescriptor<ReadingPosition>()) == 1)
    }

    /// Guards the "deleted records reappear" report: a delete must survive reopening the store.
    @Test func deleteSyncedRemovalStaysDeleted() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "attn-\(UUID().uuidString).store")
        do {
            let ctx = ModelContext(try ModelContainer.app(iCloud: false, url: url))
            SavedStoryStore.save(slug: "a", title: "A", snapshot: nil, in: ctx)
            SavedStoryStore.save(slug: "b", title: "B", snapshot: nil, in: ctx)
            SavedStoryStore.remove("a", in: ctx)
        }
        let reopened = ModelContext(try ModelContainer.app(iCloud: false, url: url))
        #expect(!SavedStoryStore.isSaved("a", in: reopened))
        #expect(SavedStoryStore.isSaved("b", in: reopened))
    }
}
