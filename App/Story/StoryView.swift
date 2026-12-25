import HuggingNewsKit
import SwiftData
import SwiftUI
import TipKit

/// One story: summary, timeline of versions, and the tweets behind it.
struct StoryView: View {
    let slug: String
    var summary: StorySummary?
    /// False for a neighbouring page in `StoryPager` that the reader hasn't settled on. Such a page shows its headline
    /// but stays out of the title, toolbar and keys, loads nothing and isn't marked as read.
    var isActive = true

    @Environment(AppEnvironment.self) private var env
    @Environment(Preferences.self) private var prefs
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Environment(\.storyStep) private var storyStep
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var saved: [SavedStory]
    @State private var model: StoryModel?
    @State private var visibleAnchors: Set<String> = []
    @State private var restoredPosition = false
    /// The reader has scrolled since the page opened, so a late restore must leave them alone.
    @State private var readerScrolled = false
    /// Paragraphs, the timeline and tweets now on screen, so a fold or resize keeps the reader's place.
    @State private var onScreen: Set<String> = []
    /// Lets Show All put the page back where it was; `offsetY` follows the reader's scrolling.
    @State private var position = ScrollPosition()
    @State private var offsetY: CGFloat = 0
    /// The page can't scroll any further down.
    @State private var atEnd = false
    @Namespace private var rotorSpace
    /// Bumped on each save (not on removal), so the bookmark bounces only when a story goes in.
    @State private var saveBounce = 0

    init(slug: String, summary: StorySummary? = nil, isActive: Bool = true) {
        self.slug = slug
        self.summary = summary
        self.isActive = isActive
        _saved = Query(filter: #Predicate<SavedStory> { $0.slug == slug })
    }

    private var isSaved: Bool { !saved.isEmpty }
    private var current: StorySummary? { model?.story?.summary ?? summary }

    /// The Next arrow appears once the Timeline or Tweets reach the screen, never over the summary.
    private var showsJump: Bool {
        guard let model, !model.tweets.isEmpty else { return false }
        return JumpButton.shows(visible: jumpVisible, in: jumpTargets(model), atEnd: atEnd)
    }

    /// What the Next arrow counts as on screen. `onScreen` carries each tweet's own visibility; `visibleAnchors`
    /// only sees the LazyVStack's direct children, so on its own the arrow couldn't tell which tweet you're on.
    private var jumpVisible: Set<String> { visibleAnchors.union(onScreen) }

    var body: some View {
        ScrollViewReader { proxy in
            content(proxy)
                .overlay(alignment: .bottomTrailing) {
                    ZStack {
                        if let model, showsJump {
                            JumpButton(targets: jumpTargets(model), visible: jumpVisible, proxy: proxy,
                                       liveNext: { JumpButton.next(after: jumpVisible, in: jumpTargets(model)) })
                                .padding()
                                .transition(.opacity.combined(with: .scale(scale: 0.8)))
                        }
                    }
                    .animation(reduceMotion ? nil : .snappy, value: showsJump)
                }
                .task(id: restoreStage) { await restorePosition(proxy) }
        }
        .navigationBarTitleDisplayMode(.inline)
        // In a background view so it can come and go with `isActive` without rebuilding the page: the title, toolbar
        // and keys all reach the navigation bar from wherever they sit in the hierarchy.
        .background {
            if isActive {
                menuShortcuts
                    .navigationTitle(current?.primaryRoutingTopic.map(KnownTags.name) ?? "Story")
                    .toolbar { toolbar }
            }
        }
        .task(id: isActive) {
            guard isActive else { return savePosition() }
            if model == nil {
                let env = env, slug = slug, context = context
                model = StoryModel(slug: slug, api: env.api, hasKey: { env.hasKey },
                                   savedSnapshot: { SavedStoryStore.fetch(slug, in: context)?.snapshot })
                StoryModel.didOpen(slug, markRead: prefs.values.markRead, in: context)
                Task { await AppTips.storyOpened.donate() }
            }
            await model?.load()
            refreshSnapshotIfSaved()
        }
        .onDisappear(perform: savePosition)
    }

    // MARK: - Content

    @ViewBuilder private func content(_ proxy: ScrollViewProxy) -> some View {
        switch model?.state {
        case .unavailable:
            ContentUnavailableView("Story Unavailable", systemImage: "doc.questionmark",
                                   description: Text("This story may have been replaced by a newer version."))
        case .offline where model?.story == nil:
            ContentUnavailableView("You're Offline", systemImage: "wifi.slash",
                                   description: Text("Save stories to read them offline."))
        case .failed:
            ContentUnavailableView {
                Label("Couldn't Load Story", systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Try Again") { Task { await model?.load() } }
            }
        default:
            scroll(proxy)
        }
    }

    /// Everything that can anchor the reading position, top to bottom.
    private var readingOrder: [String] {
        let paragraphs = SummaryText.paragraphs(model?.story?.body ?? "").indices.map(SummaryText.anchorID)
        return ["summary"] + paragraphs + (model.map(jumpTargets) ?? [])
    }

    private func scroll(_ proxy: ScrollViewProxy) -> some View {
        ScrollView {
            // 12 pt rows: tweet cards are rows of their own (see TweetsSection), and each section adds 12 pt on top.
            LazyVStack(alignment: .leading, spacing: 12) {
                header.id("summary")
                if let model {
                    if model.showsTimeline || !model.tweets.isEmpty {
                        TipView(AppTips.FoldSections())
                        TipView(AppTips.StoryPageSettings())
                    }
                    // Spelled out rather than a ForEach over the order, so TweetsSection's rows sit directly in the
                    // lazy stack next to the timeline.
                    if prefs.values.storySections.first == .tweets {
                        tweetsSection(model, proxy)
                        timelineSection(model, proxy)
                    } else {
                        timelineSection(model, proxy)
                        tweetsSection(model, proxy)
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .scrollTargetLayout()
            .frame(maxWidth: prefs.values.textWidth.maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.bottom, 80)
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }) { _, y in offsetY = y }
        .onScrollGeometryChange(for: Bool.self, of: {
            $0.visibleRect.maxY >= $0.contentSize.height + $0.contentInsets.bottom - 1
        }) { _, end in atEnd = end }
        .onScrollPhaseChange { _, phase in if phase == .interacting { readerScrolled = true } }
        .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.3) { visibleAnchors = Set($0) }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .themedBackground()
        .refreshable { await model?.load() }
        .keepsReadingAnchor(proxy) { readingOrder.first { onScreen.contains($0) } }
        .accessibilityRotor("Tweets") {
            ForEach(model.map { $0.shownTweets(tweetsDisplay($0)) } ?? []) { tweet in
                AccessibilityRotorEntry(Text(tweet.authorDisplayName ?? "@\(tweet.authorHandle)"), id: tweet.id, in: rotorSpace)
            }
        }
        .accessibilityRotor("Timeline") {
            ForEach(timelineRotorItems) { item in
                AccessibilityRotorEntry(Text(item.title), id: "tl-\(item.slug)", in: rotorSpace)
            }
        }
    }

    @ViewBuilder private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model?.state == .offline {
                Label("Offline, showing saved copy", systemImage: "wifi.slash")
                    .font(.footnote).foregroundStyle(Color.mutedText)
            }
            if let current {
                Text(current.title)
                    .font(.title2.weight(.bold))
                    .fontDesign(prefs.values.font.design)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .reportsVisibility("summary", into: $onScreen)
                MetaLine(story: current, showTweetCount: false)
                AttentionStrip(story: current, showTickers: prefs.values.showTickers)
            }
            if let body = model?.story?.body, !body.isEmpty {
                SummaryText(text: body, onScreen: $onScreen)
            } else if model?.state == .loading, current != nil {
                ProgressView().frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button(isSaved ? "Remove from Saved" : "Save", systemImage: isSaved ? "bookmark.fill" : "bookmark") { toggleSave() }
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: saveBounce)
                .symbolEffectsRemoved(reduceMotion)
                .keyboardShortcut("s", modifiers: [])
                .sensoryFeedback(.success, trigger: isSaved) { _, _ in prefs.values.haptics }
            if let current {
                ShareLink(item: current.webURL)
            }
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Menu("More", systemImage: "ellipsis") {
                if let current {
                    Button("Open on HuggingNews", systemImage: "safari") { openURL(current.webURL) }
                }
                if let storyStep {
                    Button("Next Story", systemImage: "chevron.down") { storyStep(1) }
                    Button("Previous Story", systemImage: "chevron.up") { storyStep(-1) }
                }
            }
        }
    }

    /// The More menu's keys. SwiftUI doesn't listen for shortcuts on buttons inside a closed menu, so they live here.
    private var menuShortcuts: some View {
        ZStack {
            if let current {
                Button("Open on HuggingNews") { openURL(current.webURL) }.keyboardShortcut("o", modifiers: [])
            }
            if let storyStep {
                Button("Next Story") { storyStep(1) }.keyboardShortcut("j", modifiers: [])
                Button("Previous Story") { storyStep(-1) }.keyboardShortcut("k", modifiers: [])
            }
        }
        .hidden()
    }

    private func toggleSave() {
        if isSaved {
            SavedStoryStore.remove(slug, in: context)
        } else if let current {
            SavedStoryStore.save(slug: slug, title: current.title, snapshot: model?.snapshotData, in: context)
            saveBounce += 1
        }
    }

    /// A story saved from a list has no snapshot yet; fill it in once loaded so it reads offline.
    private func refreshSnapshotIfSaved() {
        guard isSaved, model?.state == .loaded, let data = model?.snapshotData, let current else { return }
        SavedStoryStore.save(slug: slug, title: current.title, snapshot: data, in: context)
    }

    /// Timeline versions for the rotor: none while the timeline is folded away.
    private var timelineRotorItems: [StorySummary] {
        guard let model, model.showsTimeline,
              prefs.values.timelineExpanded(story: model.chain.first?.slug ?? "", versions: model.chain.count) else { return [] }
        return model.chain
    }

    // MARK: - Jump + reading position

    /// Timeline and tweet anchors, in the section order picked in Settings.
    private func jumpTargets(_ model: StoryModel) -> [String] {
        prefs.values.storySections.flatMap { section -> [String] in
            switch section {
            case .timeline: model.showsTimeline ? ["timeline"] : []
            case .tweets: model.shownTweets(tweetsDisplay(model)).map(\.id)
            }
        }
    }

    private func tweetsDisplay(_ model: StoryModel) -> PreferencesValues.TweetsDisplay {
        prefs.values.tweetsDisplay(story: model.slug)
    }

    /// Folding from the Fold Timeline button at the bottom of a long list brings the heading back to the top.
    @ViewBuilder private func timelineSection(_ model: StoryModel, _ proxy: ScrollViewProxy) -> some View {
        if model.showsTimeline {
            TimelineSection(chain: model.chain, isCurrent: model.isCurrent, rotorSpace: rotorSpace,
                            onFold: { scrollToSection("timeline", proxy) })
                .id("timeline")
                .reportsVisibility("timeline", into: $onScreen)
                .padding(.top, 12)
        }
    }

    private func tweetsSection(_ model: StoryModel, _ proxy: ScrollViewProxy) -> some View {
        TweetsSection(model: model, rotorSpace: rotorSpace, onScreen: $onScreen,
                      onDisplayChange: { display in
                          // Show All opens the list where the reader is, like a disclosure: the page stays put and
                          // the tweets continue below. Shorter displays bring the heading back instead.
                          if display == .all { holdOffset() } else { scrollToSection("tweets", proxy) }
                      })
    }

    /// Keeps the page at its current offset while the content under it changes. Left alone, the lazy stack holds on
    /// to a row on screen (the Timeline below), which lands hundreds of tweets further down.
    private func holdOffset() {
        let y = offsetY
        position.scrollTo(y: y)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            position.scrollTo(y: y)
        }
    }

    /// Brings a section heading to the top after the section changes length. Called inside the change's animation,
    /// so the scroll moves with it; scrolls again once it settles, because lazy rows below are measured late and a
    /// short page clamps the offset mid-animation.
    private func scrollToSection(_ id: String, _ proxy: ScrollViewProxy) {
        proxy.scrollTo(id, anchor: .top)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            proxy.scrollTo(id, anchor: .top)
        }
    }

    private func savePosition() {
        guard let model, model.story != nil else { return }
        // Left before the saved place could be restored: keep it rather than saving the top of the page over it.
        if !restoredPosition, !readerScrolled, savedAnchor != nil { return }
        // Paragraph-level when we have it, so reopening (or a fold) lands on the same paragraph.
        let top = readingOrder.first { onScreen.contains($0) }
            ?? (["summary"] + jumpTargets(model)).first { visibleAnchors.contains($0) } ?? "summary"
        let section = top == "summary" || top.hasPrefix("p") ? "summary" : (top == "timeline" ? "timeline" : "tweets")
        ReadingPositionStore.save(slug: slug, section: section, anchorID: top, in: context)
    }

    /// Where the reader left this story, unless that was the top.
    private var savedAnchor: String? {
        guard let anchor = ReadingPositionStore.load(slug, in: context)?.anchorID, anchor != "summary" else { return nil }
        return anchor
    }

    /// Restoring is tried when the story text arrives and again when the timeline and tweets have.
    private enum RestoreStage { case waiting, story, extras }
    private var restoreStage: RestoreStage {
        guard let model, model.story != nil else { return .waiting }
        return model.extrasLoaded ? .extras : .story
    }

    /// Puts the reader back where they left off. A paragraph can be restored as soon as the text is in. A timeline or
    /// tweet has to wait: until everything above it has loaded it isn't there yet, or isn't where it will end up.
    private func restorePosition(_ proxy: ScrollViewProxy) async {
        guard !restoredPosition, !readerScrolled, let anchor = savedAnchor else { return }
        let paragraphs = SummaryText.paragraphs(model?.story?.body ?? "").indices.map(SummaryText.anchorID)
        guard restoreStage == .extras || (restoreStage == .story && paragraphs.contains(anchor)) else { return }
        restoredPosition = true
        proxy.scrollTo(anchor, anchor: .top)
        // Lazy rows above a far-off tweet are measured on the way there, so settle once more.
        try? await Task.sleep(for: .milliseconds(350))
        if !readerScrolled { proxy.scrollTo(anchor, anchor: .top) }
    }
}

/// Selectable article text using the reading preferences.
struct SummaryText: View {
    let text: String
    /// Receives each paragraph's anchor id while it's on screen (see `keepsReadingAnchor`).
    var onScreen: Binding<Set<String>> = .constant([])
    @Environment(Preferences.self) private var prefs
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(Self.paragraphs(text).enumerated()), id: \.offset) { i, p in
                Text(p)
                    .font(.body)
                    .fontDesign(prefs.values.font.design)
                    .lineSpacing(prefs.values.lineSpacing.points * unit)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(Self.anchorID(i))
                    .reportsVisibility(Self.anchorID(i), into: onScreen)
            }
        }
        .textSelection(.enabled)
    }

    static func anchorID(_ index: Int) -> String { "p\(index)" }

    static func paragraphs(_ text: String) -> [String] {
        text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

/// Wraps the step closure so the environment value is Equatable. Like `DismissAction`, every instance compares equal:
/// the closure reads the list's live state, so swapping it in never needs to invalidate views.
struct StoryStepAction: Equatable {
    let action: (Int) -> Void
    init(_ action: @escaping (Int) -> Void) { self.action = action }
    func callAsFunction(_ delta: Int) { action(delta) }
    static func == (lhs: Self, rhs: Self) -> Bool { true }
}

extension EnvironmentValues {
    /// Steps to the next (+1) or previous (−1) story in the list that opened this one. Nil when there's no list.
    @Entry var storyStep: StoryStepAction? = nil
}

#Preview("Story") {
    let env = AppEnvironment.preview()
    NavigationStack {
        StoryView(slug: "brightwell-bank-sells-300m-halcyon-cloud-ai-loan-at-85-cents-as-lenders-5cbddb24")
    }
    .environment(env).environment(env.prefs).modelContainer(env.container)
}

#Preview("Story AX5") {
    let env = AppEnvironment.preview()
    NavigationStack {
        StoryView(slug: "brightwell-bank-sells-300m-halcyon-cloud-ai-loan-at-85-cents-as-lenders-5cbddb24")
    }
    .environment(env).environment(env.prefs).modelContainer(env.container)
    .environment(\.dynamicTypeSize, .accessibility5)
}

/// Story header band: the attention meter with the tweet count, and ticker chips.
private struct AttentionStrip: View {
    let story: StorySummary
    let showTickers: Bool

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { meter(.row); Spacer(minLength: 8); tickers(.row) }
            VStack(alignment: .leading, spacing: 8) { meter(.row); tickers(.row) }
            // The largest text sizes on iPhone: everything under everything else, so nothing runs off the page.
            VStack(alignment: .leading, spacing: 8) { meter(.column); tickers(.column) }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.meterOff.opacity(0.45), in: .rect(cornerRadius: 12, style: .continuous))
    }

    private enum Arrangement {
        case row, column
        func layout(spacing: CGFloat) -> AnyLayout {
            self == .row ? AnyLayout(HStackLayout(spacing: spacing))
                         : AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
        }
    }

    private func meter(_ arrangement: Arrangement) -> some View {
        let layout = arrangement.layout(spacing: 10)
        return layout {
            AttentionMeter(tweets: story.tweetCount, axis: .horizontal, cellLength: 12, cellThickness: 12)
                // Decoration: seven cells at the two largest sizes are wider than a small iPhone's page.
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            Text("^[\(story.tweetCount) tweet](inflect: true)")
                .font(.subheadline.weight(.semibold))
                .fixedSize() // short labels never truncate; the one-row (iPad) layout otherwise clips them
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func tickers(_ arrangement: Arrangement) -> some View {
        if showTickers, !story.tickers.isEmpty {
            let layout = arrangement.layout(spacing: 6)
            layout {
                ForEach(story.tickers.prefix(3), id: \.ticker) { ticker in
                    Text(ticker.ticker)
                        .font(.caption.weight(.semibold))
                        .fixedSize()
                        .foregroundStyle(Color.topic)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.background, in: .rect(cornerRadius: 6, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Color.topic.opacity(0.3)))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tickers: " + story.tickers.prefix(3).map(\.ticker).joined(separator: ", "))
        }
    }
}
