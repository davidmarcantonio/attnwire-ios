import HuggingNewsKit
import SwiftData
import SwiftUI

struct SearchView: View {
    @Environment(AppEnvironment.self) private var env
    @Query private var readMarks: [ReadMark]
    @State private var query = ""
    @State private var model: SearchModel?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Search")
                .storyDestinations()
                .modifier(SearchField(query: $query, pinned: typeSize.isAccessibilitySize))
        }
        .task { if model == nil { model = SearchModel(api: env.api) } }
        .onChange(of: env.pendingSearch, initial: true) { _, text in
            guard let text else { return }
            query = text
            env.pendingSearch = nil
        }
        .task(id: query) { await model?.run(query: query) }
    }

    @ViewBuilder private var content: some View {
        if let model {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                ContentUnavailableView("Search Stories", systemImage: "magnifyingglass",
                                       description: Text(env.hasKey ? "Searches the last 21 days." : "Searches the last 3 days. Add an API key in Settings for 21."))
            } else if model.results.isEmpty, model.isSearching {
                ProgressView()
            } else if let error = model.error, model.results.isEmpty {
                ContentUnavailableView(error == .offline ? "You're Offline" : "Search Failed",
                                       systemImage: error == .offline ? "wifi.slash" : "exclamationmark.triangle")
            } else if model.results.isEmpty, model.lastQuery == query.trimmingCharacters(in: .whitespacesAndNewlines) {
                ContentUnavailableView.search(text: query)
            } else {
                let read = Set(readMarks.map(\.slug))
                List {
                    Section {
                        ForEach(model.results, id: \.slug) { story in
                            StoryListRow(story: story, isRead: read.contains(story.slug))
                        }
                    } footer: {
                        // A section footer sizes itself with Dynamic Type; a plain row kept its default height.
                        if model.truncated {
                            Text("Showing the top 50 results. Try a more specific search.")
                        }
                    }
                }
                .listStyle(.plain)
                .themedBackground()
            }
        } else {
            ProgressView()
        }
    }
}

/// The search field. At accessibility text sizes in a short window (seen on the iPhone Duo folded)
/// the automatic placement collapses the navigation-bar drawer and no gesture reveals it, so pin it there.
private struct SearchField: ViewModifier {
    @Binding var query: String
    let pinned: Bool

    func body(content: Content) -> some View {
        if pinned {
            content.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Self.prompt)
        } else {
            content.searchable(text: $query, prompt: Self.prompt)
        }
    }

    private static let prompt = Text("Stories, companies, models")
}
