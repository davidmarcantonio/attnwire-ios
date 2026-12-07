import HuggingNewsKit
import SwiftUI

/// A link to a story known only by slug (TL;DR bullets, Trending, Saved).
struct StoryLink: Hashable, Identifiable {
    let slug: String
    var id: String { slug }
}

extension View {
    /// Registers story destinations for a NavigationStack that doesn't handle `StorySummary` itself.
    func storyDestinations() -> some View {
        self
            .navigationDestination(for: StorySummary.self) { StoryView(slug: $0.slug, summary: $0) }
            .storyLinkDestination()
    }

    /// Registers only the slug-based destination (for stacks that already handle `StorySummary`).
    func storyLinkDestination() -> some View {
        navigationDestination(for: StoryLink.self) { StoryView(slug: $0.slug) }
    }
}

/// Plain story list row with the shared swipe/context actions and read state.
struct StoryListRow: View {
    let story: StorySummary
    let isRead: Bool
    @Environment(Preferences.self) private var prefs

    var body: some View {
        NavigationLink(value: story) {
            FeedRow(story: story, isRead: isRead, density: prefs.values.density)
        }
        .navigationLinkIndicatorVisibility(.hidden)
        .storyActions(story)
    }
}
