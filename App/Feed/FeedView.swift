import HuggingNewsKit
import SwiftData
import SwiftUI
import TipKit

struct FeedView: View {
    @Binding var showSettings: Bool
    /// Set for a sidebar topic tab: the feed for that one tag, with a pin button instead of the filter.
    var topic: String? = nil
    /// A topic to show as the Feed filter, handed over when a sidebar topic tab folds away (compact width).
    var topicHandoff: Binding<String?>? = nil
    @Environment(AppEnvironment.self) private var env
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(Preferences.self) private var prefs
    @Query private var readMarks: [ReadMark]
    @State private var model: FeedModel?
    @State private var path: [StorySummary] = []
    /// Story rows at least half on screen, for keeping the reader's place across width changes.
    @State private var visibleSlugs: Set<String> = []
    /// Works out which rows the reader has scrolled past, for Mark as Read.
    @State private var readOnScroll = ReadOnScroll()
    @State private var isScrolling = false
    /// Slugs the last Mark All as Read added, while its Undo is offered.
    @State private var undoSlugs: [String] = []
    /// Bumped each time Mark All as Read marks something, so the checkmark bounces once per use.
    @State private var markTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle(topic.map(KnownTags.name) ?? "Feed")
                .navigationSubtitle(model.flatMap { $0.isOffline ? nil : $0.lastUpdated }.map { "Updated \($0.formatted(.dateTime.hour().minute()))" } ?? "")
                .storyLinkDestination()
                .navigationDestination(for: StorySummary.self) { story in
                    StoryView(slug: story.slug, summary: story)
                        // Next Story swaps the last item of `path` in place. Without its own identity the page would
                        // keep the old story's model, text and saved position.
                        .id(story.slug)
                        .environment(\.storyStep, StoryStepAction { step(by: $0) })
                }
                .toolbar {
                    if let topic {
                        ToolbarItem(placement: .topBarLeading) { PinTopicButton(slug: topic) }
                    } else if let model {
                        ToolbarItem(placement: .topBarLeading) {
                            TagFilterMenu(selection: Binding(get: { model.selectedTags }, set: { model.selectedTags = $0 }),
                                          favorites: prefs.values.favoriteTags)
                        }
                    }
                    ToolbarSpacer(.flexible)
                    if let model, !model.visibleGroups.isEmpty {
                        ToolbarItem {
                            Button("Mark All as Read", systemImage: "checkmark.circle") { markAllRead(model) }
                                .symbolEffect(.bounce, value: markTick)
                                .symbolEffectsRemoved(reduceMotion)
                                .accessibilityHint("Marks every story in this feed as read")
                        }
                    }
                    ToolbarItem { SettingsButton(showSettings: $showSettings) }
                }
        }
        .task {
            if model == nil {
                let env = env, prefs = prefs
                let model = FeedModel(api: env.api, hasKey: { env.hasKey }, mutedTags: { prefs.values.mutedTags })
                if let topic { model.selectedTags = [topic] }
                self.model = model
            }
            await model?.refresh()
        }
        .task(id: prefs.values.favoriteTags.isEmpty) { AppTips.FavoriteTopics.hasFavorites = !prefs.values.favoriteTags.isEmpty }
        .overlay(alignment: .bottom) {
            if !undoSlugs.isEmpty {
                UndoBar(message: "Marked \(undoSlugs.count) as read") {
                    ReadStore.unmark(undoSlugs, in: env.context)
                    undoSlugs = []
                }
                .task(id: undoSlugs) {
                    try? await Task.sleep(for: .seconds(5))
                    if !Task.isCancelled { undoSlugs = [] }
                }
            }
        }
        .onChange(of: env.foregroundTick) { Task { await model?.refresh() } }
        .onChange(of: env.keyStatus) { Task { await model?.refresh() } }
        .onChange(of: model?.selectedTags) { Task { await model?.refresh() } }
        .onChange(of: topicHandoff?.wrappedValue) { applyTopicHandoff() }
        .onChange(of: model == nil) { applyTopicHandoff() }
    }

    private func markAllRead(_ model: FeedModel) {
        let slugs = model.visibleGroups.flatMap(\.stories).map(\.slug)
        let added = ReadStore.markAllRead(slugs, in: env.context)
        guard !added.isEmpty else { return }
        markTick += 1
        undoSlugs = added
        AccessibilityNotification.Announcement("Marked \(added.count) stories as read").post()
    }

    /// Shows a topic that was open in the sidebar as this feed's filter (one chip selected).
    private func applyTopicHandoff() {
        guard let handoff = topicHandoff, let slug = handoff.wrappedValue, let model else { return }
        model.selectedTags = [slug]
        handoff.wrappedValue = nil
    }

    /// J/K on iPad/Mac: replace the open story with its neighbour in the visible feed.
    /// Steps from the story now open, read at the press: `StoryStepAction`s all compare equal, so after one step the
    /// page still has the first story's action.
    private func step(by offset: Int) {
        guard let model, let story = path.last else { return }
        let stories = model.visibleGroups.flatMap(\.stories)
        guard let i = stories.firstIndex(where: { $0.slug == story.slug }),
              stories.indices.contains(i + offset), !path.isEmpty else { return }
        path[path.count - 1] = stories[i + offset]
    }

    @ViewBuilder private var content: some View {
        if let model {
            if model.dayGroups.isEmpty, model.isLoading {
                ProgressView("Loading stories…")
            } else if model.dayGroups.isEmpty, let error = model.error {
                ContentUnavailableView {
                    Label(error == .offline ? "You're Offline" : "Couldn't Load Stories", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(error == .offline ? "Connect to the internet to load the feed." : "Pull to try again.")
                } actions: {
                    Button("Try Again") { Task { await model.refresh() } }
                }
            } else {
                list(model)
            }
        } else {
            ProgressView()
        }
    }

    private func list(_ model: FeedModel) -> some View {
        let read = Set(readMarks.map(\.slug))
        let groups = model.visibleGroups
        return ScrollViewReader { proxy in List {
            if model.isOffline { OfflineHeader() }
            if prefs.values.leadingSwipe == .save, prefs.values.trailingSwipe == .markRead, !groups.isEmpty {
                TipView(AppTips.SwipeActions())
                    .listRowSeparator(.hidden)
            }
            if topic == nil, prefs.values.favoriteTags.isEmpty, !groups.isEmpty {
                TipView(AppTips.FavoriteTopics())
                    .listRowSeparator(.hidden)
            }
            if topic == nil, !SidebarLayout.isShown(sizeClass), !prefs.values.favoriteTags.isEmpty {
                TopicChips(favorites: prefs.values.favoriteTags,
                           selection: Binding(get: { model.selectedTags }, set: { model.selectedTags = $0 }))
            }
            ForEach(groups) { group in
                Section {
                    ForEach(group.stories) { story in
                        NavigationLink(value: story) {
                            FeedRow(story: story, isRead: read.contains(story.slug), density: prefs.values.density)
                        }
                        .navigationLinkIndicatorVisibility(.hidden)
                        .storyActions(story)
                        .reportsVisibility(story.slug, into: $visibleSlugs, threshold: 0.5)
                    }
                } header: {
                    // Pinned headers are transparent on iOS 26+, so rows showed through under the nav bar.
                    // An opaque, full-width backing keeps the day label readable while it sticks.
                    Text(DayLabel.format(group.dayKey))
                        .padding(.horizontal, 16).padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(prefs.values.theme.background ?? Color(.systemBackground))
                        .listRowInsets(EdgeInsets())
                }
            }
            footer(model)
        }
        .listStyle(.plain)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .themedBackground()
        .refreshable { await model.refresh() }
        .onScrollPhaseChange { _, phase in isScrolling = phase != .idle }
        .onChange(of: visibleSlugs) {
            let passed = readOnScroll.passed(order: groups.flatMap(\.stories).map(\.slug), visible: visibleSlugs,
                                             scrolling: isScrolling)
            if prefs.values.markRead == .onScrollPast, !passed.isEmpty { ReadStore.markAllRead(passed, in: env.context) }
        }
        .keepsReadingAnchor(proxy) {
            model.visibleGroups.lazy.flatMap(\.stories).first { visibleSlugs.contains($0.slug) }?.id
        }
        }
    }

    @ViewBuilder private func footer(_ model: FeedModel) -> some View {
        switch model.footer {
        case .none: EmptyView()
        case .loadMore:
            Button("Load Earlier Days") { Task { await model.loadMore() } }
                .frame(maxWidth: .infinity, minHeight: 44)
                .onAppear { Task { await model.loadMore() } }
        case .loadingMore:
            ProgressView().frame(maxWidth: .infinity, minHeight: 44)
        case .needsKey:
            Label("Showing the last 3 days. Add your HuggingNews API key in Settings for more.", systemImage: "key")
                .font(.footnote).foregroundStyle(.secondary)
                .padding(.vertical, 8)
        }
    }
}

/// Favorite topics as one-tap filters above the iPhone feed (the iPad sidebar lists them instead).
struct TopicChips: View {
    let favorites: [String]
    @Binding var selection: Set<String>

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(favorites, id: \.self) { slug in
                    let on = selection == [slug]
                    Button {
                        selection = on ? [] : [slug]
                    } label: {
                        Text(KnownTags.name(slug))
                            .font(.subheadline.weight(on ? .semibold : .regular))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .foregroundStyle(on ? AnyShapeStyle(.background) : AnyShapeStyle(.primary))
                            .background(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.tertiary), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityHint(on ? "Shows all topics" : "Shows only this topic")
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Favorite topics")
    }
}

/// Adds or removes a topic from the favorites (sidebar on iPad, chips on iPhone).
struct PinTopicButton: View {
    let slug: String
    @Environment(Preferences.self) private var prefs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pinned = prefs.values.favoriteTags.contains(slug)
        Button(pinned ? "Remove from Favorites" : "Add to Favorites", systemImage: pinned ? "pin.fill" : "pin") {
            if let i = prefs.values.favoriteTags.firstIndex(of: slug) {
                prefs.values.favoriteTags.remove(at: i)
            } else {
                prefs.values.favoriteTags.append(slug)
            }
        }
        .contentTransition(.symbolEffect(.replace))
        .symbolEffect(.bounce, value: pinned)
        .symbolEffectsRemoved(reduceMotion)
    }
}

/// Shown above the list only when offline; the update time lives in the navigation subtitle.
struct OfflineHeader: View {
    var body: some View {
        Label("Offline, showing saved copy", systemImage: "wifi.slash")
            .font(.footnote)
            .foregroundStyle(Color.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            .listRowSeparator(.hidden)
    }
}

enum DayLabel {
    /// "Today", "Yesterday", or "Wed, Nov 26" for an Eastern-Time day key.
    static func format(_ dayKey: String) -> String {
        let eastern = TimeZone(identifier: "America/New_York")!
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = eastern
        f.dateFormat = "yyyy-MM-dd"
        guard let date = f.date(from: dayKey) else { return dayKey }
        var cal = Calendar.current
        cal.timeZone = eastern
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        // Midnight in New York is still the day before in Los Angeles, so print it in Eastern Time too.
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.timeZone = eastern
        return date.formatted(style)
    }
}

#Preview("Feed") {
    let env = AppEnvironment.preview()
    FeedView(showSettings: .constant(false)).environment(env).environment(env.prefs).modelContainer(env.container)
}

#Preview("Feed AX5") {
    let env = AppEnvironment.preview()
    FeedView(showSettings: .constant(false)).environment(env).environment(env.prefs).modelContainer(env.container)
        .environment(\.dynamicTypeSize, .accessibility5)
}

/// A short-lived bar with an Undo button, above the tab bar.
struct UndoBar: View {
    let message: String
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text(message).font(.subheadline)
            Button("Undo", action: undo).font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .glassEffect(.regular, in: .capsule)
        .padding(.bottom, 12)
        .accessibilityElement(children: .contain)
    }
}
