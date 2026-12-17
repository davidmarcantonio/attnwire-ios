import Foundation
import HuggingNewsKit
import os
import SwiftData
import Testing
@testable import Attnwire

@MainActor
struct StoryModelTests {
    static let slug = "brightwell-bank-sells-300m-halcyon-cloud-ai-loan-at-85-cents-as-lenders-5cbddb24"

    func model(_ t: RouteTransport, key: Bool = false, snapshot: Data? = nil, cache: ResponseCache? = nil) -> StoryModel {
        StoryModel(slug: Self.slug,
                   api: APIClient(transport: t, keyProvider: { key ? "k" : nil }, cache: cache),
                   hasKey: { key },
                   savedSnapshot: { snapshot })
    }

    @Test func unavailableWhenNotFound() async {
        let t = RouteTransport(["/stories/\(Self.slug)": .status(404)])
        let m = model(t)
        await m.load()
        #expect(m.state == .unavailable)
        #expect(m.story == nil)
    }

    @Test func loadsStoryChainAndTweets() async {
        let t = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .fixture("tweets"),
        ])
        let m = model(t)
        await m.load()
        #expect(m.state == .loaded)
        #expect(m.story?.summary.slug == Self.slug)
        #expect(m.chain.count == 3)
        #expect(m.tweets.count == 17)
    }

    @Test func tweetsPagingRequiresKey() async throws {
        let routes: [String: QueueTransport.Reply] = [
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .json(tweetsJSON(count: 100, total: 150)),
        ]
        let anon = RouteTransport(routes)
        let a = model(anon, key: false)
        await a.load()
        #expect(a.canLoadMoreTweets == false)
        #expect(a.tweetsNeedKey == true)
        await a.loadMoreTweets()
        #expect(anon.requests(endingWith: "/tweets").count == 1)

        let keyed = RouteTransport(routes)
        let k = model(keyed, key: true)
        await k.load()
        #expect(k.canLoadMoreTweets == true)
        await k.loadMoreTweets()
        let second = try #require(keyed.requests(endingWith: "/tweets").last)
        let offset = URLComponents(url: second, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "offset" }?.value
        #expect(offset == "100")
    }

    @Test func bigStoryLoadsOnePageAtATime() async throws {
        let keyed = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .json(tweetsJSON(count: 100, total: 660)),
        ])
        let k = model(keyed, key: true)
        await k.load()
        // Opening the story fetches the first page only, whatever the total.
        #expect(keyed.requests(endingWith: "/tweets").count == 1)
        #expect(k.tweetsRemaining == 560)
        #expect(k.nextTweetPageSize == 100)
        #expect(TweetsSection.moreTitle(next: k.nextTweetPageSize, remaining: k.tweetsRemaining) == "Show 100 More")
        #expect(TweetsSection.moreTitle(next: 60, remaining: 60) == "Show Last 60")
    }

    @Test func chainMarksCurrentStory() async {
        let t = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .fixture("tweets"),
        ])
        let m = model(t)
        await m.load()
        #expect(m.chain.filter(m.isCurrent).map(\.slug) == [Self.slug])
        #expect(m.showsTimeline)
    }

    @Test func timelineHiddenForSingleVersion() async {
        let t = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .json(#"{"truncated":false,"stories":[\#(story(Self.slug))]}"#),
            "/tweets": .fixture("tweets"),
        ])
        let m = model(t)
        await m.load()
        #expect(m.showsTimeline == false)
    }

    @Test func tweetFailureFallsBackToSelectedTweets() async {
        let t = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .status(500),
        ])
        let m = model(t)
        await m.load()
        #expect(m.state == .loaded)
        #expect(m.tweets.count == 4)
    }

    @Test func keyTweetsComeFromTheStoryAndShowPerMode() async {
        let t = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .fixture("tweets"),
        ])
        let m = model(t)
        await m.load()
        #expect(m.keyTweets.count == 4)
        #expect(m.keyTweets.first?.role == "source")
        #expect(m.allTweetCount >= 17)
        #expect(m.shownTweets(.keyTweets).map(\.id) == m.keyTweets.map(\.id))
        #expect(m.shownTweets(.all).count == 17)
        #expect(m.shownTweets(.collapsed).isEmpty)
        #expect(m.effectiveDisplay(.keyTweets) == .keyTweets)
    }

    @Test func keyTweetsModeFallsBackToAllWithoutPicks() async throws {
        // The same story with its picks removed, as an older or quieter story may come.
        var story = try #require(try JSONSerialization.jsonObject(with: fixtureData("story")) as? [String: Any])
        story["selectedTweets"] = []
        let t = RouteTransport([
            "/stories/\(Self.slug)": .json(String(decoding: try JSONSerialization.data(withJSONObject: story), as: UTF8.self)),
            "/chain": .fixture("chain"),
            "/tweets": .fixture("tweets"),
        ])
        let m = model(t)
        await m.load()
        #expect(m.keyTweets.isEmpty)
        #expect(m.effectiveDisplay(.keyTweets) == .all)
        #expect(m.shownTweets(.keyTweets).count == 17)
    }

    @Test func keyTweetsBorrowDisplayNamesFromTheFullList() async throws {
        // Put the first pick into the full list with a display name; the pick itself has none.
        let storyJSON = try #require(try JSONSerialization.jsonObject(with: fixtureData("story")) as? [String: Any])
        let pick = try #require((storyJSON["selectedTweets"] as? [[String: Any]])?.first)
        var tweets = try #require(try JSONSerialization.jsonObject(with: fixtureData("tweets")) as? [String: Any])
        var named = pick; named["authorDisplayName"] = "Named Author"
        tweets["tweets"] = [named] + (tweets["tweets"] as? [[String: Any]] ?? [])
        let t = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .json(String(decoding: try JSONSerialization.data(withJSONObject: tweets), as: UTF8.self)),
        ])
        let m = model(t)
        await m.load()
        #expect(m.keyTweets.first?.authorDisplayName == "Named Author")
    }

    @Test func opensMarkReadPerPreference() throws {
        let ctx = ModelContext(try ModelContainer.app(inMemory: true))
        StoryModel.didOpen("a", markRead: .onOpen, in: ctx)
        StoryModel.didOpen("b", markRead: .onScrollPast, in: ctx)
        #expect(ReadStore.isRead("a", in: ctx))
        #expect(!ReadStore.isRead("b", in: ctx))
    }

    @Test func savedSnapshotUsedWhenOffline() async throws {
        let snapshot = try fixtureData("story")
        let t = RouteTransport([
            "/stories/\(Self.slug)": .error(URLError(.notConnectedToInternet)),
            "/chain": .error(URLError(.notConnectedToInternet)),
            "/tweets": .error(URLError(.notConnectedToInternet)),
        ])
        let m = model(t, snapshot: snapshot, cache: tempCache())
        await m.load()
        #expect(m.state == .offline)
        #expect(m.story?.summary.slug == Self.slug)
        #expect(m.tweets.count == 4)
    }

    @Test func offlineWithoutSnapshotSaysOffline() async {
        let t = RouteTransport(["/stories/\(Self.slug)": .error(URLError(.notConnectedToInternet))])
        let m = model(t, cache: tempCache())
        await m.load()
        #expect(m.state == .offline)
        #expect(m.story == nil)
    }

    /// A 660-tweet story served 100 at a time, as the API does. `failing` turns the tweets route off.
    private func bigStory(failing: @escaping @Sendable () -> Bool = { false }) throws -> StoryModel {
        let story = try fixtureData("story"), chain = try fixtureData("chain"), tweets = try fixtureData("tweets")
        let t = ClosureTransport { url in
            if url.path().hasSuffix("/chain") { return chain }
            guard url.path().hasSuffix("/tweets") else { return story }
            if failing() { throw URLError(.notConnectedToInternet) }
            return FixtureTransport.pageTweets(tweets, offset: Int(url.queryValue("offset") ?? "") ?? 0, limit: 100, total: 660)
        }
        return StoryModel(slug: Self.slug, api: APIClient(transport: t, keyProvider: { "k" }), hasKey: { true }, savedSnapshot: { nil })
    }

    /// Coming back from a story opened on top of this one loads again; the pages the reader asked for must stay.
    @Test func loadingAgainKeepsThePagesAlreadyShown() async throws {
        let m = try bigStory()
        await m.load()
        await m.loadMoreTweets()
        await m.loadMoreTweets()
        #expect(m.tweets.count == 300)
        await m.load()
        #expect(m.tweets.count == 300)
        #expect(Set(m.tweets.map(\.id)).count == 300)
        #expect(m.tweets.first?.id == "big-0")
        #expect(m.tweets.last?.id == "big-299")
        await m.loadMoreTweets()
        #expect(m.tweets.count == 400)
    }

    @Test func failedReloadKeepsTheTweetsOnScreen() async throws {
        let offline = OSAllocatedUnfairLock(initialState: false)
        let m = try bigStory(failing: { offline.withLock { $0 } })
        await m.load()
        #expect(m.tweets.count == 100)
        offline.withLock { $0 = true }
        await m.load()
        #expect(m.tweets.count == 100)
        #expect(m.allTweetCount == 660)
    }

    /// A saved copy holds only the key tweets, so the page can't offer to show "all 17".
    @Test func offlineCopyCountsOnlyTheTweetsItHas() async throws {
        let t = RouteTransport([
            "/stories/\(Self.slug)": .error(URLError(.notConnectedToInternet)),
            "/chain": .error(URLError(.notConnectedToInternet)),
            "/tweets": .error(URLError(.notConnectedToInternet)),
        ])
        let m = model(t, snapshot: try fixtureData("story"), cache: tempCache())
        await m.load()
        #expect(m.story?.summary.tweetCount == 17)
        #expect(m.tweets.count == 4)
        #expect(m.allTweetCount == 4)
    }

    @Test func snapshotEncodesForSaving() async throws {
        let t = RouteTransport([
            "/stories/\(Self.slug)": .fixture("story"),
            "/chain": .fixture("chain"),
            "/tweets": .fixture("tweets"),
        ])
        let m = model(t)
        await m.load()
        let data = try #require(m.snapshotData)
        let decoded = try JSONDecoder.huggingNews.decode(Story.self, from: data)
        #expect(decoded.summary.slug == Self.slug)
    }
}

struct JumpButtonTests {
    @Test func nextIsAfterTopmostVisible() {
        let targets = ["timeline", "t1", "t2", "t3"]
        #expect(JumpButton.next(after: [], in: targets) == "timeline")
        #expect(JumpButton.next(after: ["t1", "t2"], in: targets) == "t2")
        #expect(JumpButton.next(after: ["t3"], in: targets) == nil)
    }

    @Test func hiddenWhileOnlyTheSummaryIsOnScreen() {
        let targets = ["timeline", "t1", "t2"]
        #expect(!JumpButton.shows(visible: [], in: targets))
        #expect(!JumpButton.shows(visible: ["summary"], in: targets))
        #expect(JumpButton.shows(visible: ["summary", "timeline"], in: targets))
        #expect(JumpButton.shows(visible: ["t1"], in: targets))
    }

    @Test func hiddenAtTheLastTweet() {
        let targets = ["timeline", "t1", "t2"]
        #expect(JumpButton.shows(visible: ["t1", "t2"], in: targets))
        #expect(!JumpButton.shows(visible: ["t2"], in: targets))
    }

    @Test func hiddenAtTheEndOfThePage() {
        let targets = ["timeline", "t1", "t2", "t3"]
        #expect(JumpButton.shows(visible: ["t1", "t2", "t3"], in: targets, atEnd: false))
        #expect(!JumpButton.shows(visible: ["t1", "t2", "t3"], in: targets, atEnd: true))
    }
}

struct TweetTextTests {
    @Test func linksAndBestBitAreMarked() {
        let s = TweetText.attributed("See https://example.com/a now. Key point here.", highlight: "Key point")
        let links = s.runs.compactMap(\.link)
        #expect(links == [URL(string: "https://example.com/a")!])
        let bold = s.runs.filter { $0.inlinePresentationIntent == .stronglyEmphasized }.map { String(s[$0.range].characters) }
        #expect(bold == ["Key point"])
    }
}
