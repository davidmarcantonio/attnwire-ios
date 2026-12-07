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
    /// More tweets exist but need an API key.
    var tweetsNeedKey: Bool { !hasKey() && tweets.count < tweetTotal }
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
                    tweets = saved.selectedTweets
                    tweetTotal = saved.selectedTweets.count
                }
                state = .offline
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
    }

    private func loadFirstTweets() async {
        isLoadingTweets = true
        defer { isLoadingTweets = false }
        if let page = try? await api.tweets(slug, offset: 0, limit: 100) {
            tweets = page.tweets
            tweetTotal = max(page.total, page.tweets.count)
        } else if let selected = story?.selectedTweets {
            tweets = selected
            tweetTotal = selected.count
        }
    }

    func loadMoreTweets() async {
        guard canLoadMoreTweets else { return }
        isLoadingTweets = true
        defer { isLoadingTweets = false }
        guard let page = try? await api.tweets(slug, offset: tweets.count, limit: 100) else { return }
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
