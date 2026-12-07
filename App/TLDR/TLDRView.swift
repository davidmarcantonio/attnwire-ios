import HuggingNewsKit
import SwiftData
import SwiftUI

struct TLDRView: View {
    @Binding var showSettings: Bool
    @Environment(AppEnvironment.self) private var env
    @Query private var readMarks: [ReadMark]
    @State private var model: TLDRModel?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(AppSection.tldr.title)
                .storyDestinations()
                .toolbar { SettingsButton(showSettings: $showSettings) }
        }
        .task {
            if model == nil { model = TLDRModel(api: env.api) }
            await model?.load()
        }
        .onChange(of: env.foregroundTick) { Task { await model?.load() } }
    }

    @ViewBuilder private var content: some View {
        switch model?.state {
        case nil, .loading?:
            ProgressView("Loading TL;DR…")
        case .notYetAvailable?:
            ContentUnavailableView("No TL;DR Yet", systemImage: "clock",
                                   description: Text("Today's summary hasn't been published. Check back soon."))
        case .offline?:
            ContentUnavailableView("You're Offline", systemImage: "wifi.slash",
                                   description: Text("Connect to the internet to load the TL;DR."))
        case .failed?:
            ContentUnavailableView {
                Label("Couldn't Load TL;DR", systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Try Again") { Task { await model?.load() } }
            }
        case .loaded?:
            if let model, let tldr = model.tldr { list(tldr, model: model) }
        }
    }

    private func list(_ tldr: TLDR, model: TLDRModel) -> some View {
        let read = Set(readMarks.map(\.slug))
        return List {
            Section {
                ForEach(tldr.bullets) { bullet in
                    NavigationLink(value: StoryLink(slug: bullet.storySlug)) {
                        Label {
                            Text(bullet.text)
                                .foregroundStyle(read.contains(bullet.storySlug) ? .secondary : .primary)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "circle.fill").font(.system(size: 6)).foregroundStyle(.tint)
                        }
                        .frame(minHeight: 44)
                        .padding(.vertical, 4)
                    }
                    .navigationLinkIndicatorVisibility(.hidden)
                    .listRowSeparator(.hidden)
                    .accessibilityLabel(bullet.text + (read.contains(bullet.storySlug) ? ". Read" : ""))
                }
            } header: {
                VStack(alignment: .leading, spacing: 4) {
                    if model.isStale { Label("Offline, showing saved copy", systemImage: "wifi.slash") }
                    if let window = TLDRWindow.label(start: tldr.windowStart, end: tldr.windowEnd) { Text(window) }
                }
                .textCase(nil)
            }
        }
        .listStyle(.plain)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .themedBackground()
        .refreshable { await model.load() }
    }
}

enum TLDRWindow {
    /// "Last 24 hours, to 8:30 AM" style label; nil when the API gives no window.
    static func label(start: Date?, end: Date?) -> String? {
        guard let end else { return nil }
        let to = end.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        guard let start else { return "Up to \(to)" }
        let hours = Int((end.timeIntervalSince(start) / 3600).rounded())
        return "The \(hours) hours to \(to)"
    }
}

#Preview {
    let env = AppEnvironment.preview()
    TLDRView(showSettings: .constant(false)).environment(env).environment(env.prefs).modelContainer(env.container)
}
