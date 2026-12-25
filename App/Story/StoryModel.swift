import Foundation
import HuggingNewsKit
import Observation
import SwiftData

@Observable final class StoryModel {
    enum State: Equatable { case loading, loaded, unavailable, offline, failed }

    let slug: String
    private(set) var story: Story?
    private(set) var chain: [StorySummary] = []
    private(set) var tweets: [Tweet] = []
    private(set) var tweetTotal = 0
    private(set) var state: State = .loading
    private(set) var isLoadingTweets = false
    /// The timeline and tweets have arrived (or failed), so what's on the page below the summary is settled.
    private(set) var extrasLoaded = false
    /// True while `tweets` holds only the story's own picks, because the full list couldn't load.
    private(set) var hasOnlyKeyTweets = false

    @ObservationIgnored private let api: APIClient
    @ObservationIgnored private let hasKey: () -> Bool
    @ObservationIgnored private let savedSnapshot: () -> Data?

    init(slug: String, api: APIClient, hasKey: @escaping () -> Bool, savedSnapshot: @escaping () -> Data?) {
        self.slug = slug
        self.api = api
        self.hasKey = hasKey
        self.savedSnapshot = savedSnapshot
    }

    /// More tweets exist on the server and we're allowed to page (anonymous gets the first page only).
    var canLoadMoreTweets: Bool { hasKey() && tweets.count < tweetTotal && !isLoadingTweets }
    /// Tweets the server has that aren't loaded yet.
    var tweetsRemaining: Int { max(tweetTotal - tweets.count, 0) }
    /// How many the next tap of Show More brings in.
    var nextTweetPageSize: Int { min(Self.tweetPageSize, tweetsRemaining) }
    /// The API's largest page.
    static let tweetPageSize = 100
    /// More tweets exist but need an API key.
    var tweetsNeedKey: Bool { !hasKey() && tweets.count < tweetTotal }
    /// The tweets HuggingNews picked for this story (up to 8, tagged by role). The story response leaves out display
    /// names, so they're filled in from the full list where it has the same tweet.
    var keyTweets: [Tweet] {
        guard let selected = story?.selectedTweets, !selected.isEmpty else { return [] }
        let names = Dictionary(tweets.compactMap { t in t.authorDisplayName.map { (t.id, $0) } }, uniquingKeysWith: { a, _ in a })
        return selected.map { tweet in
            var tweet = tweet
            if tweet.authorDisplayName?.isEmpty ?? true { tweet.authorDisplayName = names[tweet.id] }
            return tweet
        }
    }
    /// Every tweet the page can show: the full list's total, or the story's own count before that loads. Offline that's
    /// just the key tweets, so the page doesn't offer a Show All that has nothing more to show.
    var allTweetCount: Int {
        hasOnlyKeyTweets ? tweets.count : max(tweetTotal, story?.summary.tweetCount ?? 0, tweets.count)
    }
    /// The mode the page can actually show: Key Tweets needs key tweets, so without them it shows them all.
    func effectiveDisplay(_ display: PreferencesValues.TweetsDisplay) -> PreferencesValues.TweetsDisplay {
        display == .keyTweets && keyTweets.isEmpty ? .all : display
    }
    /// The tweet cards on the page in `display` mode, in order.
    func shownTweets(_ display: PreferencesValues.TweetsDisplay) -> [Tweet] {
        switch effectiveDisplay(display) {
        case .keyTweets: keyTweets
        case .all: tweets
        case .collapsed: []
        }
    }

    /// A timeline is only worth showing when there's more than one version.
    var showsTimeline: Bool { chain.count > 1 }

    func isCurrent(_ summary: StorySummary) -> Bool { summary.slug == slug }

    /// Raw JSON for `SavedStory.snapshot`, so a saved story opens offline.
    var snapshotData: Data? { story.flatMap { try? JSONEncoder.huggingNews.encode($0) } }

    func load() async {
        if story == nil { state = .loading }
        do {
            let result = try await api.cachedStory(slug)
            story = result.value
            state = result.isStale ? .offline : .loaded
        } catch let error as APIError {
            switch error {
            case .notFound:
                state = .unavailable
                return
            case .offline, .timeout:
                if let data = savedSnapshot(), let saved = try? JSONDecoder.huggingNews.decode(Story.self, from: data) {
                    story = saved
                    showOnlyKeyTweets(of: saved)
                }
                state = .offline
                extrasLoaded = true
                return
            default:
                state = story == nil ? .failed : .loaded
                return
            }
        } catch {
            state = story == nil ? .failed : .loaded
            return
        }

        // Timeline and tweets are extras: a failure here never hides the story.
        if let c = try? await api.chain(slug) { chain = c.stories }
        await loadFirstTweets()
        extrasLoaded = true
    }

    /// Loads the first page. On a reload the further pages the reader asked for stay below it.
    private func loadFirstTweets() async {
        isLoadingTweets = true
        defer { isLoadingTweets = false }
        if let page = try? await api.tweets(slug, offset: 0, limit: Self.tweetPageSize) {
            let fresh = Set(page.tweets.map(\.id))
            tweets = page.tweets + (hasOnlyKeyTweets ? [] : tweets.filter { !fresh.contains($0.id) })
            tweetTotal = max(page.total, tweets.count)
            hasOnlyKeyTweets = false
        } else if let story {
            showOnlyKeyTweets(of: story)
        }
    }

    /// Falls back to the story's own picks, unless the page already shows more than that.
    private func showOnlyKeyTweets(of story: Story) {
        guard tweets.isEmpty || hasOnlyKeyTweets else { return }
        tweets = story.selectedTweets
        tweetTotal = tweets.count
        hasOnlyKeyTweets = true
    }

    func loadMoreTweets() async {
        guard canLoadMoreTweets else { return }
        isLoadingTweets = true
        defer { isLoadingTweets = false }
        guard let page = try? await api.tweets(slug, offset: tweets.count, limit: Self.tweetPageSize) else { return }
        let known = Set(tweets.map(\.id))
        tweets += page.tweets.filter { !known.contains($0.id) }
        tweetTotal = max(page.total, tweets.count)
        if page.tweets.isEmpty { tweetTotal = tweets.count }
    }

    /// Applies the "Mark as read" preference when a story is opened.
    static func didOpen(_ slug: String, markRead: PreferencesValues.MarkRead, in context: ModelContext) {
        if markRead == .onOpen { ReadStore.markRead(slug, in: context) }
    }
}
