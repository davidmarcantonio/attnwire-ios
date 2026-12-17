@preconcurrency import CoreSpotlight
import Foundation
import HuggingNewsKit
import SwiftData

/// Saved stories in Spotlight. Only titles and the summary's first lines leave the app's store, and they
/// stay on this device (Spotlight's on-device index). Tapping a result continues to the story.
enum SpotlightIndex {
    static let domain = "com.davidmarcantonio.attnwire.saved"

    static func index(_ item: SavedStory) {
        CSSearchableIndex.default().indexSearchableItems([searchable(item)])
    }

    static func remove(_ slug: String) {
        CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: [slug])
    }

    /// Rebuilds the saved-story index, picking up saves synced from other devices.
    static func reindexAll(in context: ModelContext) {
        let items = ((try? context.fetch(FetchDescriptor<SavedStory>())) ?? []).map(searchable)
        Task {
            let index = CSSearchableIndex.default()
            // Clears first, so stories removed on another device go too. A failed delete still indexes what's here.
            try? await index.deleteSearchableItems(withDomainIdentifiers: [domain])
            try? await index.indexSearchableItems(items)
        }
    }

    static func searchable(_ item: SavedStory) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .text)
        attributes.title = item.title
        if let summary = item.summary {
            attributes.keywords = [summary.primaryRoutingTopic].compactMap { $0 }.map(TopicName.display)
                + summary.topicTags.map(\.name)
        }
        attributes.contentDescription = item.articleText.map { String($0.prefix(300)) }
        let searchable = CSSearchableItem(uniqueIdentifier: item.slug, domainIdentifier: domain, attributeSet: attributes)
        searchable.expirationDate = .distantFuture
        return searchable
    }
}

extension SavedStory {
    /// The article text from the offline snapshot, when one was captured.
    var articleText: String? {
        snapshot.flatMap { try? JSONDecoder.huggingNews.decode(Story.self, from: $0).body }
    }
}
