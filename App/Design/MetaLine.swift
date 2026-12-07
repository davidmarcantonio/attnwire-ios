import HuggingNewsKit
import SwiftUI

/// Topic · age · ↻ Updated · N tweets · tickers, on one short line. Symbols always paired with text.
struct MetaLine: View {
    let story: StorySummary
    var showTickers = false
    /// Off in the story header, whose attention strip already shows the count.
    var showTweetCount = true

    /// One flowing Text so it wraps like prose at large Dynamic Type sizes (no squeezed columns).
    var body: some View {
        var parts: [Text] = []
        // The site labels fresh stories NEW; shown as a word, not a colour, so it survives any theme.
        if story.isFreshStory { parts.append(Text("New").fontWeight(.bold).foregroundStyle(Color.primary)) }
        if let topic = story.primaryRoutingTopic {
            parts.append(Text(TopicName.display(topic)).fontWeight(.semibold).foregroundStyle(Color.topic))
        }
        if let date = story.publishedAt { parts.append(Text(ShortAge.format(date))) }
        if story.isUpdate { parts.append(Text("\(Image(systemName: "arrow.triangle.2.circlepath")) Updated")) }
        if showTweetCount { parts.append(Text("^[\(story.tweetCount) tweet](inflect: true)")) }
        if showTickers, !story.tickers.isEmpty {
            parts.append(Text(story.tickers.prefix(3).map(\.ticker).joined(separator: ", ")))
        }
        let line = parts.dropFirst().reduce(parts.first ?? Text("")) { Text("\($0)  ·  \($1)") }
        return line
            .font(.footnote)
            .foregroundStyle(Color.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            // Spoken without the SF Symbol names that Text interpolation would otherwise read out.
            .accessibilityLabel(Self.metaText(story))
    }

    static func accessibilityText(_ story: StorySummary) -> String { story.title + ". " + metaText(story) }

    /// Topic, date, update flag and tweet count as plain words.
    static func metaText(_ story: StorySummary) -> String {
        var parts: [String] = []
        if story.isFreshStory { parts.append("New story") }
        if let topic = story.primaryRoutingTopic { parts.append(TopicName.display(topic)) }
        if let date = story.publishedAt { parts.append(date.formatted(.relative(presentation: .named))) }
        if story.isUpdate { parts.append("Updated story") }
        parts.append(story.tweetCount == 1 ? "1 tweet" : "\(story.tweetCount) tweets")
        return parts.joined(separator: ". ")
    }
}

extension StorySummary {
    /// The API marks follow-up stories with an `update-` slug prefix; the feed has no chain count.
    var isUpdate: Bool { slug.hasPrefix("update-") }
}

/// Readable topic names: "business" → "Business", "us-markets" → "US markets", known tags by their site names.
nonisolated enum TopicName {
    private static let acronyms: Set<String> = ["ai", "us", "uk", "eu", "ipo", "llm", "gpu"]

    static func display(_ slug: String) -> String {
        if let known = KnownTags.all.first(where: { $0.slug == slug }) { return known.name }
        let words = slug.split(separator: "-").map(String.init)
        guard !words.isEmpty else { return slug }
        return words.enumerated().map { i, word in
            if acronyms.contains(word.lowercased()) { return word.uppercased() }
            return i == 0 ? word.prefix(1).uppercased() + word.dropFirst() : word.lowercased()
        }.joined(separator: " ")
    }
}

/// Compact ages for list rows: "5m", "13h", "3d", then a short date. VoiceOver gets the long form.
enum ShortAge {
    static func format(_ date: Date, now: Date = .now) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        switch seconds {
        case ..<60: return "now"
        case ..<3600: return "\(Int(seconds / 60))m"
        case ..<86_400: return "\(Int(seconds / 3600))h"
        case ..<(7 * 86_400): return "\(Int(seconds / 86_400))d"
        default: return date.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}
