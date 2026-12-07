import AppIntents
import Foundation
import HuggingNewsKit

/// A HuggingNews topic tag, for Shortcuts and Siri parameters.
struct TopicEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Topic"
    static let defaultQuery = TopicQuery()

    let id: String
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(slug: String) { id = slug; name = KnownTags.name(slug) }
}

struct TopicQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [TopicEntity] {
        identifiers.map(TopicEntity.init(slug:))
    }
    func entities(matching string: String) async throws -> [TopicEntity] {
        KnownTags.all.filter { $0.name.localizedStandardContains(string) || $0.slug.localizedStandardContains(string) }
            .map { TopicEntity(slug: $0.slug) }
    }
    func suggestedEntities() async throws -> [TopicEntity] { KnownTags.all.map { TopicEntity(slug: $0.slug) } }
}

/// Reads out the top TL;DR bullets without opening the app. Uses the copy the widget shares when it's
/// under an hour old, so asking Siri repeatedly doesn't add API load.
struct GetTLDRIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Today's TL;DR"
    static let description = IntentDescription("The top AI stories from the last 24 hours, from HuggingNews.")

    @Parameter(title: "Number of Stories", default: 5, inclusiveRange: (1, 8))
    var count: Int

    func perform() async throws -> some IntentResult & ReturnsValue<[String]> & ProvidesDialog {
        let bullets = try await Self.bullets()
        let top = Array(bullets.prefix(count))
        guard !top.isEmpty else { return .result(value: [], dialog: "The TL;DR isn't available right now.") }
        let spoken = top.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        return .result(value: top, dialog: "From HuggingNews:\n\(spoken)")
    }

    static func bullets() async throws -> [String] {
        if let shared = WidgetTLDRStore.load(), shared.isFresh() { return shared.bullets.map(\.text) }
        let api = APIClient(transport: URLSessionTransport(), keyProvider: { nil })
        let tldr = try await api.tldr()
        WidgetTLDRStore.save(WidgetTLDR(tldr, fetchedAt: .now))
        return tldr.bullets.map(\.text)
    }
}

struct OpenTLDRIntent: AppIntent {
    static let title: LocalizedStringResource = "Open TL;DR"
    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(DeepLink.tldr.url))
    }
}

struct SearchStoriesIntent: AppIntent {
    static let title: LocalizedStringResource = "Search Attnwire"
    static let description = IntentDescription("Opens Attnwire and searches recent stories.")

    @Parameter(title: "Search For")
    var text: String

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(DeepLink.search(text).url))
    }
}

struct OpenTopicIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Topic"
    static let description = IntentDescription("Opens the feed for one topic.")

    @Parameter(title: "Topic")
    var topic: TopicEntity

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(DeepLink.topic(topic.id).url))
    }
}

struct OpenSavedIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Saved Stories"
    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(DeepLink.saved.url))
    }
}

struct AttnwireShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: GetTLDRIntent(), phrases: ["Get the \(.applicationName) TL;DR", "What's the AI news in \(.applicationName)"],
                    shortTitle: "Today's TL;DR", systemImageName: "text.append")
        AppShortcut(intent: OpenTopicIntent(), phrases: ["Open \(\.$topic) in \(.applicationName)"],
                    shortTitle: "Open Topic", systemImageName: "tag")
        AppShortcut(intent: SearchStoriesIntent(), phrases: ["Search \(.applicationName)"],
                    shortTitle: "Search", systemImageName: "magnifyingglass")
        AppShortcut(intent: OpenSavedIntent(), phrases: ["Open my saved stories in \(.applicationName)"],
                    shortTitle: "Saved Stories", systemImageName: "bookmark")
    }
}
