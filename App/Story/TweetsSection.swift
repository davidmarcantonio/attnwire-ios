import HuggingNewsKit
import SwiftUI

/// The tweets behind a story. Sits where comments would, so real comments could replace it later.
struct TweetsSection: View {
    let model: StoryModel
    let rotorSpace: Namespace.ID
    var onScreen: Binding<Set<String>> = .constant([])

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Tweets", systemImage: "bubble.left.and.text.bubble.right",
                         detail: model.tweetTotal > 0 ? "\(model.tweetTotal)" : nil)
                .id("tweets")
            if model.tweets.isEmpty {
                if model.state == .loading || model.isLoadingTweets {
                    ProgressView().frame(maxWidth: .infinity)
                } else {
                    Text("No tweets for this story.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            ForEach(model.tweets) { tweet in
                TweetCard(tweet: tweet)
                    .id(tweet.id)
                    .reportsVisibility(tweet.id, into: onScreen)
                    .accessibilityRotorEntry(id: tweet.id, in: rotorSpace)
            }
            footer
        }
    }

    @ViewBuilder private var footer: some View {
        if model.canLoadMoreTweets {
            Button("Load More Tweets") { Task { await model.loadMoreTweets() } }
                .frame(maxWidth: .infinity, minHeight: 44)
                .onAppear { Task { await model.loadMoreTweets() } }
        } else if model.isLoadingTweets, !model.tweets.isEmpty {
            ProgressView().frame(maxWidth: .infinity, minHeight: 44)
        } else if model.tweetsNeedKey {
            Label("Showing \(model.tweets.count) of \(model.tweetTotal) tweets. Add your HuggingNews API key in Settings to see all.",
                  systemImage: "key")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}

struct TweetCard: View {
    let tweet: Tweet
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            author
            Text(TweetText.attributed(tweet.text, highlight: tweet.bestBit))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            if let quoted = tweet.quotedTweetText, !quoted.isEmpty {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 1).fill(.tertiary).frame(width: 3)
                    Text(TweetText.attributed(quoted, highlight: nil))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Quoted tweet: \(quoted)")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Open on X") { if let url = tweet.url { openURL(url) } }
    }

    private var authorLabel: String {
        var parts: [String] = []
        if let name = tweet.authorDisplayName, !name.isEmpty { parts.append(name) }
        parts.append("@\(tweet.authorHandle)")
        if let date = tweet.tweetedAt { parts.append(date.formatted(.relative(presentation: .named))) }
        return parts.joined(separator: ", ")
    }

    private var author: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                                                  : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        return HStack(alignment: .firstTextBaseline) {
            layout {
                if let name = tweet.authorDisplayName, !name.isEmpty {
                    Text(name).font(.subheadline.weight(.semibold))
                }
                Text("@\(tweet.authorHandle)").font(.subheadline).foregroundStyle(.secondary)
                if let date = tweet.tweetedAt {
                    Text(date, format: .relative(presentation: .named)).font(.caption).foregroundStyle(Color.mutedText)
                }
            }
            // One element as tall as the Open on X button: a combined element would shrink to the text's 18 pt
            // and fail the 44 pt target check on iPad.
            .frame(minHeight: 44, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(authorLabel)
            Spacer(minLength: 8)
            if let url = tweet.url {
                Button("Open on X", systemImage: "arrow.up.right.square") { openURL(url) }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
        }
    }
}

enum TweetText {
    /// Tweet text with tappable links; the API's "best bit" quote is bolded and tinted so it stands out without color alone.
    static func attributed(_ text: String, highlight: String?) -> AttributedString {
        var s = AttributedString(text)
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let ns = text as NSString
            for match in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                guard let url = match.url, ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
                      let r = Range(match.range, in: text),
                      let lower = AttributedString.Index(r.lowerBound, within: s),
                      let upper = AttributedString.Index(r.upperBound, within: s) else { continue }
                s[lower..<upper].link = url
            }
        }
        if let highlight, !highlight.isEmpty, let range = s.range(of: highlight) {
            s[range].inlinePresentationIntent = .stronglyEmphasized
            s[range].backgroundColor = Color.accentColor.opacity(0.18)
        }
        return s
    }
}
