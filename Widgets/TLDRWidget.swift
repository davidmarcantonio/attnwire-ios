import HuggingNewsKit
import SwiftUI
import WidgetKit

/// Links the widget opens in the app. Kept in sync with `DeepLink` in the app target.
enum WidgetLinks {
    static let tldr = URL(string: "attnwire://tldr")!
    static func story(_ slug: String) -> URL {
        var parts = URLComponents()
        parts.scheme = "attnwire"; parts.host = "story"; parts.path = "/" + slug
        return parts.url ?? tldr
    }
}

struct TLDREntry: TimelineEntry {
    let date: Date
    let tldr: WidgetTLDR?

    static let sample = TLDREntry(date: .now, tldr: WidgetTLDR(bullets: [
        .init(text: "A frontier lab ships a new open-weights model with a long context window.", slug: "sample-1"),
        .init(text: "Chipmakers report record AI data-center demand.", slug: "sample-2"),
        .init(text: "Regulators publish draft rules for AI model disclosures.", slug: "sample-3"),
    ], windowEnd: .now, fetchedAt: .now))
}

struct TLDRProvider: TimelineProvider {
    func placeholder(in context: Context) -> TLDREntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (TLDREntry) -> Void) {
        completion(context.isPreview ? .sample : TLDREntry(date: .now, tldr: WidgetTLDRStore.load() ?? TLDREntry.sample.tldr))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<TLDREntry>) -> Void) {
        Task {
            let tldr = await Self.currentTLDR()
            let next = Date.now.addingTimeInterval(WidgetTLDRStore.maxAge)
            completion(Timeline(entries: [TLDREntry(date: .now, tldr: tldr)], policy: .after(next)))
        }
    }

    /// The shared copy when it's under an hour old; otherwise one anonymous `/api/tldr` request.
    /// On failure it keeps showing the last copy with its time.
    static func currentTLDR() async -> WidgetTLDR? {
        let cached = WidgetTLDRStore.load()
        if let cached, cached.isFresh() { return cached }
        let api = APIClient(transport: URLSessionTransport(), keyProvider: { nil })
        guard let tldr = try? await api.tldr() else { return cached }
        let fresh = WidgetTLDR(tldr, fetchedAt: .now)
        WidgetTLDRStore.save(fresh)
        return fresh
    }
}

struct TLDRWidget: Widget {
    static let kind = "TLDRWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: TLDRProvider()) { entry in
            TLDRWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("TL;DR")
        .description("The top AI stories from the last 24 hours, from HuggingNews.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct TLDRWidgetView: View {
    let entry: TLDREntry
    @Environment(\.widgetFamily) private var family

    private var bullets: [WidgetTLDR.Bullet] { entry.tldr?.bullets ?? [] }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(inlineText).widgetURL(WidgetLinks.tldr)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("TL;DR").font(.caption2.weight(.semibold)).widgetAccentable()
                Text(bullets.first?.text ?? "Open Attnwire to load the TL;DR.")
                    .font(.caption).lineLimit(3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(bullets.first.map { WidgetLinks.story($0.slug) } ?? WidgetLinks.tldr)
        case .systemSmall:
            VStack(alignment: .leading, spacing: 6) {
                header
                Text(bullets.first?.text ?? "Open Attnwire to load the TL;DR.")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(5)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(bullets.first.map { WidgetLinks.story($0.slug) } ?? WidgetLinks.tldr)
        default:
            list(count: family == .systemLarge ? 6 : 3)
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text("TL;DR").font(.caption.weight(.bold)).foregroundStyle(.tint)
            Spacer(minLength: 0)
            if let fetched = entry.tldr?.fetchedAt {
                Text(fetched, format: .dateTime.hour().minute()).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func list(count: Int) -> some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 10 : 6) {
            header
            if bullets.isEmpty {
                Text("Open Attnwire to load the TL;DR.").font(.subheadline)
            }
            ForEach(bullets.prefix(count), id: \.self) { bullet in
                Link(destination: WidgetLinks.story(bullet.slug)) {
                    Text(bullet.text)
                        .font(.subheadline)
                        .lineLimit(family == .systemLarge ? 3 : 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Spacer(minLength: 0)
        }
        .widgetURL(WidgetLinks.tldr)
    }

    private var inlineText: String {
        guard let fetched = entry.tldr?.fetchedAt else { return "TL;DR" }
        return "TL;DR · " + fetched.formatted(.dateTime.hour().minute())
    }
}

#Preview(as: .systemMedium) { TLDRWidget() } timeline: { TLDREntry.sample }
