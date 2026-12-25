import HuggingNewsKit
import SwiftUI
import TipKit

/// The tweets behind a story. Sits where comments would, so real comments could replace it later.
///
/// Three ways to show them (`PreferencesValues.TweetsDisplay`): the story's key tweets with Show All below, every
/// tweet newest first, or folded to a one-tweet preview. Key Tweets keeps the section the same height on a 3-tweet
/// story and a 1,000-tweet one, so a Timeline below it stays in reach. The heading folds and opens the section; the
/// choice is saved per story, and stories the reader hasn't touched follow the Tweets setting.
///
/// The body is a `Group`, not a stack, so each card lands as its own row of the story's `LazyVStack` and only the
/// cards on screen get built. A 660-tweet story used to build every card at once. Further pages load only on a tap.
struct TweetsSection: View {
    let model: StoryModel
    let rotorSpace: Namespace.ID
    var onScreen: Binding<Set<String>> = .constant([])
    /// Called inside the change's animation with the new display, so the page can keep the reader's place. With lazy
    /// rows the stack otherwise holds whatever row is on screen, which can land far away.
    var onDisplayChange: (PreferencesValues.TweetsDisplay) -> Void = { _ in }

    @Environment(Preferences.self) private var prefs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var display: PreferencesValues.TweetsDisplay {
        model.effectiveDisplay(prefs.values.tweetsDisplay(story: model.slug))
    }
    private var hasMoreThanKey: Bool { !model.keyTweets.isEmpty && model.allTweetCount > model.keyTweets.count }

    var body: some View {
        Group {
            heading
                .id("tweets")
                // The page's rows sit 12 pt apart; this keeps 24 pt between sections, as before.
                .padding(.top, 12)
            switch display {
            case .collapsed:
                preview
            case .keyTweets:
                // At most 8 cards: one row is cheap, and keeps the common layout as it was before lazy cards.
                VStack(spacing: 12) {
                    cards(model.keyTweets)
                    if hasMoreThanKey { showAllButton }
                }
            case .all:
                if hasMoreThanKey { allNote }
                if model.tweets.isEmpty { emptyState }
                cards(model.tweets)
                footer
            }
        }
    }

    // MARK: - Heading

    private var heading: some View {
        let count = model.allTweetCount
        let open = display != .collapsed
        return Button(action: toggle) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SectionTitle(title: "Tweets", systemImage: "bubble.left.and.text.bubble.right",
                             detail: count > 0 ? "\(count)" : nil)
                // Same quarter turn as the Timeline's chevron.
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                    .rotationEffect(.degrees(open ? 90 : 0))
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count > 0 ? "Tweets, \(count)" : "Tweets")
        .accessibilityValue(open ? "Expanded" : "Collapsed")
        .accessibilityHint(open ? "Hides the tweets" : "Shows the tweets")
        .accessibilityAddTraits([.isHeader, .isButton])
        .accessibilityIdentifier("tweets-toggle")
    }

    // MARK: - Modes

    private func cards(_ tweets: [Tweet]) -> some View {
        ForEach(tweets) { tweet in
            TweetCard(tweet: tweet)
                .id(tweet.id)
                .reportsVisibility(tweet.id, into: onScreen)
                .accessibilityRotorEntry(id: tweet.id, in: rotorSpace)
        }
    }

    private var showAllButton: some View {
        Button { set(.all) } label: {
            // No chevron: a down chevron is how the section headings say "open", and this list isn't open yet.
            Text("Show All \(model.allTweetCount) Tweets")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityHint("Shows every tweet, newest first")
        .accessibilityIdentifier("tweets-show-all")
    }

    /// Under the heading in All mode: what the list is, and the way back to the short version.
    private var allNote: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { allNoteText; Spacer(minLength: 8); keyButton }
            VStack(alignment: .leading, spacing: 4) { allNoteText; keyButton }
        }
    }

    private var allNoteText: some View {
        Text("All tweets, newest first").font(.footnote).foregroundStyle(Color.mutedText)
    }

    private var keyButton: some View {
        Button("Show Key Tweets") {
            set(.keyTweets)
        }
        .font(.footnote.weight(.semibold))
        .frame(minHeight: 44)
        .contentShape(.rect)
        .buttonStyle(.borderless)
        .accessibilityHint("Shows only the \(model.keyTweets.count) tweets picked for this story")
        .accessibilityIdentifier("tweets-show-key")
    }

    /// Folded: the first tweet that would show, cut to three lines, and how many more are behind it.
    @ViewBuilder private var preview: some View {
        let key = model.keyTweets
        if let first = key.first ?? model.tweets.first {
            let others = key.isEmpty ? model.allTweetCount - 1 : key.count - 1
            Button(action: toggle) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(first.text)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                    Text(Self.previewCaption(handle: first.authorHandle, others: others, key: !key.isEmpty))
                        .font(.caption)
                        .foregroundStyle(Color.mutedText)
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .background(.background.secondary, in: .rect(cornerRadius: 16))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Shows the tweets")
            .accessibilityIdentifier("tweets-preview")
            .transition(.opacity)
        } else {
            emptyState
        }
    }

    /// "@handle and 7 more key tweets" under a folded section's preview.
    static func previewCaption(handle: String, others: Int, key: Bool) -> String {
        guard others > 0 else { return "@\(handle)" }
        let noun = key ? "key tweet" : "tweet"
        return "@\(handle) and \(others) more \(noun)\(others == 1 ? "" : "s")"
    }

    @ViewBuilder private var emptyState: some View {
        if model.state == .loading || model.isLoadingTweets {
            ProgressView().frame(maxWidth: .infinity)
        } else if model.tweets.isEmpty {
            Text("No tweets for this story.").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    /// Under All mode's list: how far through you are and a button for the next page. Pages never load by themselves,
    /// so a huge story costs only the pages the reader asks for.
    @ViewBuilder private var footer: some View {
        if model.canLoadMoreTweets || (model.isLoadingTweets && !model.tweets.isEmpty) {
            VStack(spacing: 6) {
                Button { Task { await model.loadMoreTweets() } } label: {
                    ZStack {
                        // Both labels stay laid out so the button keeps its size while a page loads.
                        Text(Self.moreTitle(next: model.nextTweetPageSize, remaining: model.tweetsRemaining))
                            .opacity(model.isLoadingTweets ? 0 : 1)
                        ProgressView().opacity(model.isLoadingTweets ? 1 : 0)
                    }
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(model.isLoadingTweets)
                .accessibilityLabel(model.isLoadingTweets ? "Loading tweets"
                                    : Self.moreTitle(next: model.nextTweetPageSize, remaining: model.tweetsRemaining))
                .accessibilityIdentifier("tweets-load-more")
                Text("\(model.tweets.count) of \(model.tweetTotal) shown")
                    .font(.footnote)
                    .foregroundStyle(Color.mutedText)
                    .accessibilityIdentifier("tweets-progress")
            }
        } else if model.tweetsNeedKey {
            Label("Showing \(model.tweets.count) of \(model.tweetTotal) tweets. Add your HuggingNews API key in Settings to see all.",
                  systemImage: "key")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    /// "Show 100 More", or "Show Last 60" when that's the end of the list.
    static func moreTitle(next: Int, remaining: Int) -> String {
        next >= remaining ? "Show Last \(remaining)" : "Show \(next) More"
    }

    // MARK: - Changes

    /// Folds an open section, or opens a folded one the way the Tweets setting starts (Key Tweets if that's Collapsed).
    private func toggle() {
        AppTips.FoldSections().invalidate(reason: .actionPerformed)
        if display == .collapsed {
            let start = prefs.values.tweetsDisplay
            set(start == .collapsed ? .keyTweets : start)
        } else {
            set(.collapsed)
        }
    }

    private func set(_ display: PreferencesValues.TweetsDisplay) {
        let change = { prefs.values.setTweets(story: model.slug, display: display); onDisplayChange(display) }
        if reduceMotion { change() } else { withAnimation(.snappy, change) }
    }
}

struct TweetCard: View {
    let tweet: Tweet
    @Environment(\.openURL) private var openURL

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
        if let role = roleLabel { parts.append(role) }
        return parts.joined(separator: ", ")
    }

    /// HuggingNews's tag for why a key tweet was picked (source, analysis, commentary, support, signal).
    private var roleLabel: String? {
        guard let role = tweet.role?.trimmingCharacters(in: .whitespaces), !role.isEmpty else { return nil }
        return role.prefix(1).uppercased() + role.dropFirst()
    }

    private var author: some View {
        // Level with the 44 pt button; on a shared baseline, a second line would push the card's text down.
        HStack(alignment: .top) {
            // A handle has no spaces, so a squeezed column breaks it mid-word. Nothing here shares a row it doesn't
            // fit: one row if everything does, then two or three, then one line each (the largest text sizes).
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { name.fixedSize(); handle.fixedSize(); date.fixedSize(); role }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { name.fixedSize(); role }
                    HStack(alignment: .firstTextBaseline, spacing: 6) { handle.fixedSize(); date.fixedSize() }
                }
                VStack(alignment: .leading, spacing: 2) {
                    name.fixedSize()
                    handle.fixedSize()
                    HStack(alignment: .firstTextBaseline, spacing: 6) { date.fixedSize(); role }
                }
                VStack(alignment: .leading, spacing: 2) {
                    name
                    handle.lineLimit(1).minimumScaleFactor(0.5)
                    date
                    role
                }
            }
            // One element as tall as the Open on X button: a combined element would shrink to the text's 18 pt
            // and fail the 44 pt target check on iPad.
            .frame(minHeight: 44, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(authorLabel)
            // UI tests find tweets by this; the label's date wording changes as the fixtures age.
            .accessibilityIdentifier("tweet-author")
            Spacer(minLength: 8)
            if let url = tweet.url {
                Button("Open on X", systemImage: "arrow.up.right.square") { openURL(url) }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
        }
    }

    @ViewBuilder private var name: some View {
        if let name = tweet.authorDisplayName, !name.isEmpty {
            Text(name).font(.subheadline.weight(.semibold))
        }
    }

    private var handle: some View {
        Text("@\(tweet.authorHandle)").font(.subheadline).foregroundStyle(.secondary)
    }

    @ViewBuilder private var date: some View {
        if let date = tweet.tweetedAt {
            Text(date, format: .relative(presentation: .named)).font(.caption).foregroundStyle(Color.mutedText)
        }
    }

    @ViewBuilder private var role: some View {
        if let roleLabel {
            Text(roleLabel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.mutedText)
                .fixedSize()
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .overlay(Capsule().strokeBorder(.quaternary))
        }
    }
}

enum TweetText {
    /// Built once: making a detector per card was a measurable share of a long list's layout time.
    private static let linkDetector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    /// Tweet text with tappable links; the API's "best bit" quote is bolded and tinted so it stands out without color alone.
    static func attributed(_ text: String, highlight: String?) -> AttributedString {
        var s = AttributedString(text)
        if let detector = linkDetector {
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
