import HuggingNewsKit
import SwiftData
import SwiftUI
import TipKit

/// Swipe / accessibility actions shared by every story list.
struct StoryActions: ViewModifier {
    let story: StorySummary
    @Environment(\.modelContext) private var context
    @Environment(Preferences.self) private var prefs
    @Query private var saved: [SavedStory]

    init(story: StorySummary) {
        self.story = story
        let slug = story.slug
        _saved = Query(filter: #Predicate<SavedStory> { $0.slug == slug })
    }

    private var isSaved: Bool { !saved.isEmpty }

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading, allowsFullSwipe: true) { button(for: prefs.values.leadingSwipe) }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) { button(for: prefs.values.trailingSwipe) }
            .accessibilityAction(named: isSaved ? "Remove from Saved" : "Save") { toggleSave() }
            .accessibilityAction(named: "Mark as Read") { ReadStore.markRead(story.slug, in: context) }
            .contextMenu {
                Button(isSaved ? "Remove from Saved" : "Save", systemImage: isSaved ? "bookmark.slash" : "bookmark") { toggleSave() }
                Button("Mark as Read", systemImage: "checkmark.circle") { ReadStore.markRead(story.slug, in: context) }
                ShareLink(item: story.webURL)
            }
            .sensoryFeedback(.success, trigger: isSaved) { _, _ in prefs.values.haptics }
    }

    @ViewBuilder private func button(for action: PreferencesValues.SwipeAction) -> some View {
        switch action {
        case .save:
            Button(isSaved ? "Unsave" : "Save", systemImage: isSaved ? "bookmark.slash" : "bookmark") { swiped(); toggleSave() }
                .tint(prefs.values.accent.color)
        case .markRead:
            Button("Read", systemImage: "checkmark.circle") { swiped(); ReadStore.markRead(story.slug, in: context) }
                .tint(.gray)
        case .share:
            ShareLink(item: story.webURL)
        case .none:
            EmptyView()
        }
    }

    /// Someone who swipes has found the gesture; the feed's swipe tip can go.
    private func swiped() { AppTips.SwipeActions().invalidate(reason: .actionPerformed) }

    private func toggleSave() {
        if isSaved { SavedStoryStore.remove(story.slug, in: context) }
        else { SavedStoryStore.save(slug: story.slug, title: story.title, snapshot: nil, in: context) }
    }
}

extension View {
    func storyActions(_ story: StorySummary) -> some View { modifier(StoryActions(story: story)) }
}
