import Foundation
import HuggingNewsKit

/// Serves bundled JSON for previews and `-UITestStubAPI` runs. Never used in production.
nonisolated struct FixtureTransport: HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url?.path() ?? ""
        let name: String
        if path.hasSuffix("/tweets") { name = "tweets" }
        else if path.hasSuffix("/chain") { name = "chain" }
        else if path.hasSuffix("/tldr") { name = "tldr" }
        else if path.hasSuffix("/trending") { name = "trending" }
        else if path.hasSuffix("/stories") { name = request.url?.query()?.contains("query=") == true ? "search" : "feed" }
        else { name = "story" }
        let arguments = ProcessInfo.processInfo.arguments
        // UI tests: `-UITestSlowExtras 1500` holds back the timeline, then the tweets, like a slow network (milliseconds).
        if name == "chain" || name == "tweets", let i = arguments.firstIndex(of: "-UITestSlowExtras"),
           arguments.indices.contains(i + 1), let delay = Int(arguments[i + 1]) {
            try await Task.sleep(for: .milliseconds(delay))
        }
        var data = Self.bundled(name)
        // `-UITestEachStory` answers with the story that was asked for, not the same one every time.
        if name == "story", arguments.contains("-UITestEachStory") {
            data = Self.story(data, as: request.url?.lastPathComponent ?? "", from: Self.bundled("feed"))
        }
        // `-UITestArticleLink` puts a link to an article in the first key tweet.
        if name == "story", arguments.contains("-UITestArticleLink") { data = Self.addArticleLink(data) }
        if name == "feed", let tags = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "tags" })?.value {
            data = Self.filterFeed(data, tags: Set(tags.split(separator: ",").map(String.init)))
        }
        // UI tests: `-UITestLongTimeline` gives the story a hot story's 39 versions.
        if name == "chain", ProcessInfo.processInfo.arguments.contains("-UITestLongTimeline") {
            data = Self.stretchChain(data, to: 39)
        }
        // `-UITestManyTweets` gives it a busy story's first page: 100 tweets of 237.
        if name == "tweets", ProcessInfo.processInfo.arguments.contains("-UITestManyTweets") {
            data = Self.stretchTweets(data, to: 100, total: 237)
        }
        // `-UITestBigStory`: a 660-tweet story served 100 at a time, honoring `offset`.
        if name == "tweets", ProcessInfo.processInfo.arguments.contains("-UITestBigStory") {
            let offset = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "offset" }.flatMap { Int($0.value ?? "") } ?? 0
            data = Self.pageTweets(data, offset: offset, limit: 100, total: 660)
        }
        return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }

    private static func bundled(_ name: String) -> Data {
        Bundle.main.url(forResource: name, withExtension: "json").flatMap { try? Data(contentsOf: $0) } ?? Data("{}".utf8)
    }

    /// The story fixture with the slug and title of `slug` in the feed fixture.
    static func story(_ data: Data, as slug: String, from feed: Data) -> Data {
        guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let groups = (try? JSONSerialization.jsonObject(with: feed) as? [String: Any])?["dayGroups"] as? [[String: Any]],
              let match = groups.flatMap({ $0["stories"] as? [[String: Any]] ?? [] }).first(where: { $0["slug"] as? String == slug })
        else { return data }
        root["slug"] = slug
        root["title"] = match["title"]
        return (try? JSONSerialization.data(withJSONObject: root)) ?? data
    }

    /// Starts the first key tweet with a link, so it's on the card's first line.
    static func addArticleLink(_ data: Data) -> Data {
        guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              var tweets = root["selectedTweets"] as? [[String: Any]], !tweets.isEmpty else { return data }
        tweets[0]["text"] = "https://example.com/article " + (tweets[0]["text"] as? String ?? "")
        root["selectedTweets"] = tweets
        return (try? JSONSerialization.data(withJSONObject: root)) ?? data
    }

    /// Repeats the earlier versions (with unique slugs) ahead of the current one until the chain has `count` stories.
    static func stretchChain(_ data: Data, to count: Int) -> Data {
        guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let stories = root["stories"] as? [[String: Any]], stories.count > 1, stories.count < count else { return data }
        let earlier = Array(stories.dropLast())
        let extra = (0..<(count - stories.count)).map { i -> [String: Any] in
            var s = earlier[i % earlier.count]
            s["slug"] = "\(s["slug"] as? String ?? "v")-\(i)"
            return s
        }
        root["stories"] = extra + stories
        return (try? JSONSerialization.data(withJSONObject: root)) ?? data
    }

    /// Repeats the tweets (with unique ids) until the page has `count`, and reports `total` on the server.
    static func stretchTweets(_ data: Data, to count: Int, total: Int) -> Data {
        guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tweets = root["tweets"] as? [[String: Any]], !tweets.isEmpty, tweets.count < count else { return data }
        root["tweets"] = (0..<count).map { i -> [String: Any] in
            var t = tweets[i % tweets.count]
            if i >= tweets.count { t["tweetId"] = "\(t["tweetId"] as? String ?? "t")-\(i)" }
            return t
        }
        root["total"] = total
        root["truncated"] = true
        return (try? JSONSerialization.data(withJSONObject: root)) ?? data
    }

    /// One page of a `total`-tweet story built from the fixture's tweets, with ids unique across pages.
    static func pageTweets(_ data: Data, offset: Int, limit: Int, total: Int) -> Data {
        guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tweets = root["tweets"] as? [[String: Any]], !tweets.isEmpty else { return data }
        let range = offset..<min(offset + limit, total)
        root["tweets"] = range.map { i -> [String: Any] in
            var t = tweets[i % tweets.count]
            t["tweetId"] = "big-\(i)"
            return t
        }
        root["total"] = total
        root["truncated"] = range.upperBound < total
        return (try? JSONSerialization.data(withJSONObject: root)) ?? data
    }

    /// Keeps only stories carrying one of `tags` (like the API's `tags=` filter, without parent matching).
    static func filterFeed(_ data: Data, tags: Set<String>) -> Data {
        guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let groups = root["dayGroups"] as? [[String: Any]] else { return data }
        root["dayGroups"] = groups.compactMap { group -> [String: Any]? in
            let stories = (group["stories"] as? [[String: Any]] ?? []).filter { story in
                let slugs = (story["topicTags"] as? [[String: Any]] ?? []).compactMap { $0["slug"] as? String }
                    + (story["routingTopicKeys"] as? [String] ?? [])
                return slugs.contains(where: tags.contains)
            }
            guard !stories.isEmpty else { return nil }
            var g = group; g["stories"] = stories; return g
        }
        return (try? JSONSerialization.data(withJSONObject: root)) ?? data
    }
}
