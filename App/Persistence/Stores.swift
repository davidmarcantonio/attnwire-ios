import Foundation
import SwiftData

/// Predicates use plain equality only (OS 27 optional-chaining predicate reports).
enum ReadStore {
    static func markRead(_ slug: String, in context: ModelContext) {
        guard !isRead(slug, in: context) else { return }
        context.insert(ReadMark(slug: slug))
        try? context.save()
    }

    /// Marks several stories read with one save, so iCloud sync sends one batch. Returns the slugs it added.
    @discardableResult
    static func markAllRead(_ slugs: [String], in context: ModelContext) -> [String] {
        let existing = Set(((try? context.fetch(FetchDescriptor<ReadMark>())) ?? []).map(\.slug))
        var added: [String] = []
        for slug in slugs where !existing.contains(slug) && !added.contains(slug) {
            context.insert(ReadMark(slug: slug))
            added.append(slug)
        }
        if !added.isEmpty { try? context.save() }
        return added
    }

    /// Undo for `markAllRead`: removes exactly the marks it added.
    static func unmark(_ slugs: [String], in context: ModelContext) {
        guard !slugs.isEmpty else { return }
        let set = Set(slugs)
        for mark in (try? context.fetch(FetchDescriptor<ReadMark>())) ?? [] where set.contains(mark.slug) {
            context.delete(mark)
        }
        try? context.save()
    }

    static func isRead(_ slug: String, in context: ModelContext) -> Bool {
        let d = FetchDescriptor<ReadMark>(predicate: #Predicate { $0.slug == slug })
        return ((try? context.fetchCount(d)) ?? 0) > 0
    }
}

enum SavedStoryStore {
    static func save(slug: String, title: String, snapshot: Data?, in context: ModelContext) {
        if let existing = fetch(slug, in: context) {
            existing.title = title
            if let snapshot { existing.snapshot = snapshot }
        } else {
            context.insert(SavedStory(slug: slug, title: title, snapshot: snapshot))
        }
        try? context.save()
        if let item = fetch(slug, in: context) { SpotlightIndex.index(item) }
    }

    static func remove(_ slug: String, in context: ModelContext) {
        let d = FetchDescriptor<SavedStory>(predicate: #Predicate { $0.slug == slug })
        for item in (try? context.fetch(d)) ?? [] { context.delete(item) }
        try? context.save()
        SpotlightIndex.remove(slug)
    }

    static func isSaved(_ slug: String, in context: ModelContext) -> Bool { fetch(slug, in: context) != nil }

    static func fetch(_ slug: String, in context: ModelContext) -> SavedStory? {
        var d = FetchDescriptor<SavedStory>(predicate: #Predicate { $0.slug == slug })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }
}

enum ReadingPositionStore {
    static func save(slug: String, section: String, anchorID: String?, in context: ModelContext) {
        let d = FetchDescriptor<ReadingPosition>(predicate: #Predicate { $0.slug == slug })
        if let existing = try? context.fetch(d).first {
            existing.section = section; existing.anchorID = anchorID; existing.updatedAt = .now
        } else {
            context.insert(ReadingPosition(slug: slug, section: section, anchorID: anchorID))
        }
        try? context.save()
    }

    static func load(_ slug: String, in context: ModelContext) -> ReadingPosition? {
        let d = FetchDescriptor<ReadingPosition>(predicate: #Predicate { $0.slug == slug })
        return try? context.fetch(d).max(by: { $0.updatedAt < $1.updatedAt })
    }
}
