import Foundation

public struct Tweet: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var authorHandle: String
    public var authorDisplayName: String?
    public var url: URL?
    public var tweetedAt: Date?
    public var text: String
    public var bestBit: String?
    public var role: String?
    public var quotedTweetText: String?

    enum CodingKeys: String, CodingKey {
        case id = "tweetId", authorHandle, authorDisplayName, url, tweetedAt, text, bestBit, role, quotedTweetText
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        authorHandle = c.value(String.self, .authorHandle) ?? ""
        authorDisplayName = c.value(String.self, .authorDisplayName)
        url = c.value(String.self, .url).flatMap(URL.init(string:))
        tweetedAt = c.value(Date.self, .tweetedAt)
        text = c.value(String.self, .text) ?? ""
        bestBit = c.value(String.self, .bestBit)
        role = c.value(String.self, .role)
        quotedTweetText = c.value(String.self, .quotedTweetText)
    }
}

public struct TweetPage: Decodable, Sendable {
    public var total: Int
    public var sourceCount: Int
    public var truncated: Bool
    public var tweets: [Tweet]

    enum CodingKeys: String, CodingKey { case total, sourceCount, truncated, tweets }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tweets = c.lossy([Tweet].self, forKey: .tweets)
        total = c.value(Int.self, .total) ?? tweets.count
        sourceCount = c.value(Int.self, .sourceCount) ?? 0
        truncated = c.value(Bool.self, .truncated) ?? false
    }
}
