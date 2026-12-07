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
    /// Legacy synced copy; no longer read. The device-local choice is AppEnvironment.iCloudSync.
    var iCloudSync = true

    init() {}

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
    }
}
