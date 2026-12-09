import Foundation

/// Every user setting. Stored as one encoded blob (never as persisted structs/enums — OS 27 SwiftData crash reports).
nonisolated struct PreferencesValues: Codable, Equatable, Sendable {
    enum Density: String, Codable, CaseIterable, Sendable { case compact, comfortable }
    enum MarkRead: String, Codable, CaseIterable, Sendable { case onOpen, onScrollPast }
    enum ReadingFont: String, Codable, CaseIterable, Sendable { case system, serif, mono }
    enum LineSpacing: String, Codable, CaseIterable, Sendable { case tight, standard, relaxed }
    enum TextWidth: String, Codable, CaseIterable, Sendable { case readable, wide, full }
    enum OpenLinksIn: String, Codable, CaseIterable, Sendable { case inApp, safari }
    enum Theme: String, Codable, CaseIterable, Sendable { case system, light, dark, sepia }
    enum Accent: String, Codable, CaseIterable, Sendable { case wireGreen, attnPurple, signalYellow, ocean, mint, coral, graphite }
    enum AppIcon: String, Codable, CaseIterable, Sendable { case `default`, mono, night }
    enum SwipeAction: String, Codable, CaseIterable, Sendable { case save, markRead, share, none }
    /// Sections below a story's headline and summary, in the order the reader picked.
    ///
    /// Adding one (say `comments`, if the API grows them): add the case in its default position, then fix the
    /// switches the compiler flags (story page, jump targets, labels). Readers who never reordered get the new
    /// default order; readers who did get the new section appended after theirs. Older app versions keep a
    /// section they don't know in its place when they save, so a synced order survives a mixed-version setup.
    /// A section with nothing to show for a story (no versions, no comments) should hide itself on the page.
    enum StorySection: String, Codable, CaseIterable, Sendable {
        case timeline, tweets

        /// Known sections from `raw`, each once, in the saved order; any missing section is appended in default order.
        /// Unknown values (from a newer app version) are skipped, so the rest of the order survives.
        static func normalized(_ raw: [String]) -> [StorySection] {
            var seen = Set<StorySection>()
            let known = raw.compactMap(StorySection.init(rawValue:)).filter { seen.insert($0).inserted }
            return known + allCases.filter { !seen.contains($0) }
        }

        /// Writes `order` back into a saved order, keeping each entry this build doesn't know in its slot.
        static func merging(_ order: [StorySection], into raw: [String]) -> [String] {
            var pending = order[...]
            var seen = Set<String>()
            var out: [String] = []
            for entry in raw where seen.insert(entry).inserted {
                if StorySection(rawValue: entry) == nil { out.append(entry) }
                else if let next = pending.popFirst() { out.append(next.rawValue) }
            }
            return out + pending.map(\.rawValue)
        }
    }
    /// How timelines start. Tapping a timeline's heading overrides it for that story only (see `timelineFolds`).
    enum TimelineDisplay: String, Codable, CaseIterable, Sendable {
        case automatic, expanded, collapsed
        /// Automatic opens timelines with up to this many versions and collapses longer ones.
        static let automaticLimit = 5
        func isExpanded(versions: Int) -> Bool {
            switch self {
            case .automatic: versions <= Self.automaticLimit
            case .expanded: true
            case .collapsed: false
            }
        }
    }

    /// How a story's tweets start. Tapping the Tweets heading, Show All or Show Key Tweets overrides it for that
    /// story only (see `tweetChoices`).
    enum TweetsDisplay: String, Codable, CaseIterable, Sendable {
        /// The tweets HuggingNews picks for the story (up to 8), with Show All below them.
        case keyTweets
        /// Every tweet, newest first.
        case all
        /// The heading and a one-tweet preview.
        case collapsed
    }

    var defaultTab: AppSection = .feed
    var favoriteTags: [String] = []
    var mutedTags: [String] = []
    var density: Density = .compact
    var showTickers = true
    var markRead: MarkRead = .onOpen
    var font: ReadingFont = .system
    var lineSpacing: LineSpacing = .standard
    var textWidth: TextWidth = .readable
    var openInReader = true
    var openLinksIn: OpenLinksIn = .inApp
    var openXInApp = true
    var theme: Theme = .system
    var accent: Accent = .wireGreen
    var appIcon: AppIcon = .default
    var leadingSwipe: SwipeAction = .save
    var trailingSwipe: SwipeAction = .markRead
    var haptics = true
    /// Saved as raw names, empty until the reader reorders, so new sections and unknown names both survive.
    var storySectionOrder: [String] = []
    var timelineDisplay: TimelineDisplay = .automatic
    /// Per-story open/folded choices, oldest first, capped at `timelineFoldLimit`.
    var timelineFolds: [TimelineFold] = []
    var tweetsDisplay: TweetsDisplay = .keyTweets
    /// Per-story tweet choices, oldest first, capped at `tweetChoiceLimit`.
    var tweetChoices: [TweetsChoice] = []
    /// Legacy synced copy; no longer read. The device-local choice is AppEnvironment.iCloudSync.
    var iCloudSync = true

    init() {}

    /// A reader's open or folded choice for one story's timeline. `story` is the oldest version's slug, which every
    /// version in the chain shares, so the choice holds when stepping between versions.
    struct TimelineFold: Codable, Equatable, Sendable {
        var story: String
        var expanded: Bool
    }
    static let timelineFoldLimit = 100

    /// The reader's choice for this story if they made one, otherwise the Timeline setting's default.
    func timelineExpanded(story: String, versions: Int) -> Bool {
        timelineFolds.last { $0.story == story }?.expanded ?? timelineDisplay.isExpanded(versions: versions)
    }

    /// Remembers the choice for one story; the oldest choices drop off past the limit.
    mutating func setTimeline(story: String, expanded: Bool) {
        timelineFolds.removeAll { $0.story == story }
        timelineFolds.append(TimelineFold(story: story, expanded: expanded))
        if timelineFolds.count > Self.timelineFoldLimit { timelineFolds.removeFirst(timelineFolds.count - Self.timelineFoldLimit) }
    }

    /// A reader's choice for one story's tweets. `story` is that version's slug: each version has its own tweets.
    struct TweetsChoice: Codable, Equatable, Sendable {
        var story: String
        var display: TweetsDisplay
    }
    static let tweetChoiceLimit = 100

    /// The reader's choice for this story if they made one, otherwise the Tweets setting.
    func tweetsDisplay(story: String) -> TweetsDisplay {
        tweetChoices.last { $0.story == story }?.display ?? tweetsDisplay
    }

    /// Remembers the choice for one story; the oldest choices drop off past the limit.
    mutating func setTweets(story: String, display: TweetsDisplay) {
        tweetChoices.removeAll { $0.story == story }
        tweetChoices.append(TweetsChoice(story: story, display: display))
        if tweetChoices.count > Self.tweetChoiceLimit { tweetChoices.removeFirst(tweetChoices.count - Self.tweetChoiceLimit) }
    }

    /// Story sections in display order. Setting the default order (with no unknown names saved) clears the saved
    /// order, so the reader keeps following the app's default as it changes.
    var storySections: [StorySection] {
        get { StorySection.normalized(storySectionOrder) }
        set {
            let hasUnknown = storySectionOrder.contains { StorySection(rawValue: $0) == nil }
            storySectionOrder = newValue == StorySection.allCases && !hasUnknown
                ? [] : StorySection.merging(newValue, into: storySectionOrder)
        }
    }

    /// Tolerant decode: unknown or missing keys fall back to defaults, so adding a setting never resets the rest.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PreferencesValues()
        func v<T: Decodable>(_ k: CodingKeys, _ fallback: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? fallback }
        defaultTab = v(.defaultTab, d.defaultTab); favoriteTags = v(.favoriteTags, d.favoriteTags)
        mutedTags = v(.mutedTags, d.mutedTags); density = v(.density, d.density)
        showTickers = v(.showTickers, d.showTickers); markRead = v(.markRead, d.markRead)
        font = v(.font, d.font); lineSpacing = v(.lineSpacing, d.lineSpacing); textWidth = v(.textWidth, d.textWidth)
        openInReader = v(.openInReader, d.openInReader); openLinksIn = v(.openLinksIn, d.openLinksIn)
        openXInApp = v(.openXInApp, d.openXInApp); theme = v(.theme, d.theme); accent = v(.accent, d.accent)
        appIcon = v(.appIcon, d.appIcon); leadingSwipe = v(.leadingSwipe, d.leadingSwipe)
        trailingSwipe = v(.trailingSwipe, d.trailingSwipe); haptics = v(.haptics, d.haptics); iCloudSync = v(.iCloudSync, d.iCloudSync)
        storySectionOrder = v(.storySectionOrder, d.storySectionOrder)
        timelineDisplay = v(.timelineDisplay, d.timelineDisplay)
        timelineFolds = v(.timelineFolds, d.timelineFolds)
        tweetsDisplay = v(.tweetsDisplay, d.tweetsDisplay)
        tweetChoices = v(.tweetChoices, d.tweetChoices)
    }
}
