import Foundation

public struct TopicTag: Codable, Hashable, Sendable {
    public var slug: String
    public var name: String
}

public struct Ticker: Codable, Hashable, Sendable {
    public var ticker: String
    public var kind: String?
    public var role: String?
    public var name: String?
    public var hubKey: String?
}

public struct StorySummary: Codable, Hashable, Identifiable, Sendable {
    public var id: String { slug }
    public var slug: String
    public var title: String
    public var publishedAt: Date?
    public var eventTimeApprox: Date?
    public var isFreshStory: Bool
    public var tweetCount: Int
    public var authorCount: Int
    public var routingTopicKeys: [String]
    public var primaryRoutingTopic: String?
    public var topicTags: [TopicTag]
    public var tickers: [Ticker]
    public var isSuperseded: Bool

    public var webURL: URL {
        var url = URL(string: "https://huggingnews.com")!
        if let topic = primaryRoutingTopic, !topic.isEmpty { url.append(path: topic) }
        url.append(path: slug)
        return url
    }

    enum CodingKeys: String, CodingKey {
        case slug, title, publishedAt, eventTimeApprox, isFreshStory, tweetCount, authorCount
        case routingTopicKeys, primaryRoutingTopic, topicTags, tickers, isSuperseded
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        slug = try c.decode(String.self, forKey: .slug)
        title = try c.decode(String.self, forKey: .title)
        publishedAt = c.value(Date.self, .publishedAt)
        eventTimeApprox = c.value(Date.self, .eventTimeApprox)
        isFreshStory = c.value(Bool.self, .isFreshStory) ?? false
        tweetCount = c.value(Int.self, .tweetCount) ?? 0
        authorCount = c.value(Int.self, .authorCount) ?? 0
        routingTopicKeys = c.lossy([String].self, forKey: .routingTopicKeys)
        primaryRoutingTopic = c.value(String.self, .primaryRoutingTopic)
        topicTags = c.lossy([TopicTag].self, forKey: .topicTags)
        tickers = c.lossy([Ticker].self, forKey: .tickers)
        isSuperseded = c.value(Bool.self, .isSuperseded) ?? false
    }
}
