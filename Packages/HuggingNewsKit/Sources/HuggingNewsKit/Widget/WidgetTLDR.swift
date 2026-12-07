import Foundation

/// The slice of the TL;DR that the Home Screen widget shows, shared between the app and the widget
/// extension through the App Group container. The app writes it after each TL;DR load; the widget
/// reads it and only fetches `/api/tldr` itself when this copy is older than `WidgetTLDRStore.maxAge`.
public struct WidgetTLDR: Codable, Equatable, Sendable {
    public struct Bullet: Codable, Hashable, Sendable {
        public var text: String
        public var slug: String
        public init(text: String, slug: String) { self.text = text; self.slug = slug }
    }

    public var bullets: [Bullet]
    public var windowEnd: Date?
    public var fetchedAt: Date

    public init(bullets: [Bullet], windowEnd: Date?, fetchedAt: Date) {
        self.bullets = bullets; self.windowEnd = windowEnd; self.fetchedAt = fetchedAt
    }

    /// Keeps the top bullets only; the largest widget shows six.
    public init(_ tldr: TLDR, fetchedAt: Date) {
        self.init(bullets: tldr.bullets.prefix(8).map { Bullet(text: $0.text, slug: $0.storySlug) },
                  windowEnd: tldr.windowEnd, fetchedAt: fetchedAt)
    }

    /// Same bullets as another copy (ignores fetch time), so the app only reloads the widget on real changes.
    public func sameContent(as other: WidgetTLDR?) -> Bool {
        guard let other else { return false }
        return bullets == other.bullets && windowEnd == other.windowEnd
    }

    public func isFresh(now: Date = .now) -> Bool { now.timeIntervalSince(fetchedAt) < WidgetTLDRStore.maxAge }
}

/// Reads and writes the shared `WidgetTLDR` file. Everything is best effort: a missing App Group
/// (unsigned test builds) just means no shared copy.
public enum WidgetTLDRStore {
    public static let appGroup = "group.com.davidmarcantonio.attnwire"
    /// The widget asks HuggingNews at most once an hour per device.
    public static let maxAge: TimeInterval = 60 * 60

    public static var defaultURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: "widget-tldr.json")
    }

    public static func load(from url: URL? = defaultURL) -> WidgetTLDR? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder.huggingNews.decode(WidgetTLDR.self, from: data)
    }

    public static func save(_ value: WidgetTLDR, to url: URL? = defaultURL) {
        guard let url, let data = try? JSONEncoder.huggingNews.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
