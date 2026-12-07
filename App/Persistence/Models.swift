import Foundation
import SwiftData

// CloudKit rules: every property defaulted or optional, no unique constraints, no relationships.

@Model final class SavedStory {
    var slug: String = ""
    var title: String = ""
    /// Raw `/stories/{slug}` JSON, for offline reading.
    var snapshot: Data?
    var savedAt: Date = Date.now

    init(slug: String, title: String, snapshot: Data?, savedAt: Date = .now) {
        self.slug = slug; self.title = title; self.snapshot = snapshot; self.savedAt = savedAt
    }
}

@Model final class ReadMark {
    var slug: String = ""
    var readAt: Date = Date.now
    init(slug: String, readAt: Date = .now) { self.slug = slug; self.readAt = readAt }
}

@Model final class ReadingPosition {
    var slug: String = ""
    var section: String = "summary"
    var anchorID: String?
    var updatedAt: Date = Date.now
    init(slug: String, section: String, anchorID: String?, updatedAt: Date = .now) {
        self.slug = slug; self.section = section; self.anchorID = anchorID; self.updatedAt = updatedAt
    }
}

@Model final class PreferencesRecord {
    var blob: Data?
    var updatedAt: Date = Date.now
    init(values: PreferencesValues, updatedAt: Date = .now) {
        self.blob = try? JSONEncoder().encode(values); self.updatedAt = updatedAt
    }
    var values: PreferencesValues? { blob.flatMap { try? JSONDecoder().decode(PreferencesValues.self, from: $0) } }
}
