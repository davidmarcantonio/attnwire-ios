import HuggingNewsKit
import SwiftData
import SwiftUI

struct SavedView: View {
    @Binding var showSettings: Bool
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedStory.savedAt, order: .reverse) private var saved: [SavedStory]
    @Query private var readMarks: [ReadMark]

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(AppSection.saved.title)
                .storyDestinations()
                .toolbar {
                    if !saved.isEmpty { ToolbarItem(placement: .topBarLeading) { EditButton() } }
                    ToolbarSpacer(.flexible)
                    ToolbarItem { SettingsButton(showSettings: $showSettings) }
                }
        }
    }

    @ViewBuilder private var content: some View {
        if saved.isEmpty {
            ContentUnavailableView("No Saved Stories", systemImage: "bookmark",
                                   description: Text("Swipe right on a story, or tap the bookmark, to save it here. Saved stories sync with iCloud and open offline."))
        } else {
            let read = Set(readMarks.map(\.slug))
            List {
                ForEach(saved) { item in
                    NavigationLink(value: StoryLink(slug: item.slug)) {
                        SavedRow(item: item, isRead: read.contains(item.slug))
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Remove", systemImage: "bookmark.slash", role: .destructive) {
                            SavedStoryStore.remove(item.slug, in: context)
                        }
                    }
                    .contextMenu {
                        Button("Remove from Saved", systemImage: "bookmark.slash", role: .destructive) {
                            SavedStoryStore.remove(item.slug, in: context)
                        }
                        if let url = item.summary?.webURL { ShareLink(item: url) }
                    }
                    .accessibilityAction(named: "Remove from Saved") { SavedStoryStore.remove(item.slug, in: context) }
                }
                .onDelete { offsets in
                    for i in offsets { SavedStoryStore.remove(saved[i].slug, in: context) }
                }
            }
            .listStyle(.plain)
            .scrollEdgeEffectStyle(.soft, for: .top)
            .themedBackground()
        }
    }
}

struct SavedRow: View {
    let item: SavedStory
    let isRead: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.title)
                .font(.headline)
                .foregroundStyle(isRead ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
            if let summary = item.summary {
                MetaLine(story: summary)
            }
            HStack(spacing: 6) {
                Text("Saved \(item.savedAt, format: .relative(presentation: .named))")
                if item.snapshot != nil {
                    Text("·")
                    Text("\(Image(systemName: "arrow.down.circle")) Available offline")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

extension SavedStory {
    /// The story summary from the offline snapshot, when one was captured.
    var summary: StorySummary? {
        snapshot.flatMap { try? JSONDecoder.huggingNews.decode(Story.self, from: $0).summary }
    }
}

#Preview("Saved") {
    let env = AppEnvironment.preview()
    SavedStoryStore.save(slug: "a", title: "A saved story with a fairly long title that wraps", snapshot: nil, in: env.context)
    return SavedView(showSettings: .constant(false)).environment(env).environment(env.prefs).modelContainer(env.container)
}
