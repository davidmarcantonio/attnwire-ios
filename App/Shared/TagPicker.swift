import HuggingNewsKit
import SwiftUI

/// Picks HuggingNews topic tags: the chosen ones first (reorder or swipe to remove), then the site's
/// AI taxonomy, other site topics, and any other tags on today's stories.
struct TagPicker: View {
    let title: String
    @Binding var selection: [String]
    let footer: String
    @Environment(AppEnvironment.self) private var env
    @State private var seenToday: [KnownTags.Tag] = []

    var body: some View {
        List {
            Section {
                if selection.isEmpty {
                    Text("None yet. Tap a topic below to add it.").foregroundStyle(Color.mutedText)
                } else {
                    ForEach(selection, id: \.self) { slug in
                        Text(KnownTags.name(slug))
                    }
                    .onDelete { selection.remove(atOffsets: $0) }
                    .onMove { selection.move(fromOffsets: $0, toOffset: $1) }
                }
            } header: {
                Text("Chosen")
            } footer: {
                Text(footer)
            }
            Section("AI") { rows(KnownTags.ai, indentChildren: true) }
            Section("More Topics") { rows(KnownTags.more) }
            if !seenToday.isEmpty {
                Section("Also in Today's Stories") { rows(seenToday) }
            }
        }
        .navigationTitle(title)
        .toolbar { if !selection.isEmpty { EditButton() } }
        .task { await loadSeenToday() }
    }

    private func rows(_ tags: [KnownTags.Tag], indentChildren: Bool = false) -> some View {
        ForEach(tags, id: \.slug) { tag in
            let on = selection.contains(tag.slug)
            Button {
                if let i = selection.firstIndex(of: tag.slug) { selection.remove(at: i) } else { selection.append(tag.slug) }
            } label: {
                HStack {
                    Text(tag.name)
                        .foregroundStyle(.primary)
                        .padding(.leading, indentChildren && KnownTags.isChild(tag.slug) ? 16 : 0)
                    Spacer()
                    if on { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }
                .contentShape(.rect)
            }
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    /// Tags on the current feed that aren't in the known lists, most used first. Uses the cached feed.
    private func loadSeenToday() async {
        guard let page = try? await env.api.cachedFeed(tags: [], before: nil).value else { return }
        let known = Set(KnownTags.all.map(\.slug) + ["ai"])
        var counts: [String: (name: String, count: Int)] = [:]
        for story in page.dayGroups.flatMap(\.stories) {
            for tag in story.topicTags where !known.contains(tag.slug) {
                counts[tag.slug, default: (tag.name, 0)].count += 1
            }
        }
        seenToday = counts.sorted { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : $0.key < $1.key }
            .map { (slug: $0.key, name: $0.value.name) }
    }
}
