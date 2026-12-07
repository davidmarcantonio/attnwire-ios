import Foundation

public struct DayGroup: Decodable, Identifiable, Sendable {
    public var id: String { dayKey }
    public var dayKey: String
    public var stories: [StorySummary]

    enum CodingKeys: String, CodingKey { case dayKey, stories }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dayKey = try c.decode(String.self, forKey: .dayKey)
        stories = c.lossy([StorySummary].self, forKey: .stories)
    }
}

public struct FeedPage: Decodable, Sendable {
    public var dayGroups: [DayGroup]
    public var hasMore: Bool
    public var nextBeforeDayKey: String?
    public var lastUpdatedAt: Date?

    enum CodingKeys: String, CodingKey { case dayGroups, hasMore, nextBeforeDayKey, lastUpdatedAt }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dayGroups = c.lossy([DayGroup].self, forKey: .dayGroups)
        hasMore = c.value(Bool.self, .hasMore) ?? false
        nextBeforeDayKey = c.value(String.self, .nextBeforeDayKey)
        lastUpdatedAt = c.value(Date.self, .lastUpdatedAt)
    }
}

public struct SearchResult: Decodable, Sendable {
    public var query: String
    public var stories: [StorySummary]
    public var truncated: Bool

    enum CodingKeys: String, CodingKey { case query, stories, truncated }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        query = c.value(String.self, .query) ?? ""
        stories = c.lossy([StorySummary].self, forKey: .stories)
        truncated = c.value(Bool.self, .truncated) ?? false
    }
}
