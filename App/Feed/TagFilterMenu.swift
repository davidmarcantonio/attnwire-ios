import SwiftUI

struct TagFilterMenu: View {
    @Binding var selection: Set<String>
    let favorites: [String]

    var body: some View {
        Menu {
            Button("All Topics", systemImage: selection.isEmpty ? "checkmark" : "") { selection = [] }
            if !favorites.isEmpty {
                Section("Favorites") { ForEach(favorites, id: \.self, content: toggle) }
            }
            Section("AI") { ForEach(KnownTags.ai.map(\.slug).filter { !favorites.contains($0) }, id: \.self, content: toggle) }
            Section("More Topics") { ForEach(KnownTags.more.map(\.slug).filter { !favorites.contains($0) }, id: \.self, content: toggle) }
        } label: {
            Label(selection.isEmpty ? "Filter" : "Filtered (\(selection.count))",
                  systemImage: selection.isEmpty ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
        }
        .accessibilityValue(selection.isEmpty ? "All topics" : selection.map(KnownTags.name).sorted().joined(separator: ", "))
    }

    private func toggle(_ slug: String) -> some View {
        Button(KnownTags.name(slug), systemImage: selection.contains(slug) ? "checkmark" : "") {
            if selection.contains(slug) { selection.remove(slug) } else { selection.insert(slug) }
        }
    }
}
