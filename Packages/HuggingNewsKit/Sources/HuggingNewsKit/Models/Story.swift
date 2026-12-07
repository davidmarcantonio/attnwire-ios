import Foundation

public struct Story: Decodable, Sendable {
    public var summary: StorySummary
    /// Article text (JSON field `summary`).
    public var body: String?
    public var selectedTweets: [Tweet]
    public var supersedes: StorySummary?

    enum CodingKeys: String, CodingKey { case summary, selectedTweets, supersedes }

    public init(from decoder: any Decoder) throws {
        summary = try StorySummary(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        body = c.value(String.self, .summary)
        selectedTweets = c.lossy([Tweet].self, forKey: .selectedTweets)
        supersedes = c.value(StorySummary.self, .supersedes)
    }
}

public struct Chain: Decodable, Sendable {
    public var truncated: Bool
    public var stories: [StorySummary]

    enum CodingKeys: String, CodingKey { case truncated, stories }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        truncated = c.value(Bool.self, .truncated) ?? false
        stories = c.lossy([StorySummary].self, forKey: .stories)
    }
}

extension Story: Encodable {
    /// Writes the same flat shape the API returns, so a saved snapshot decodes with `Story.init(from:)`.
    public func encode(to encoder: any Encoder) throws {
        try summary.encode(to: encoder)
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(body, forKey: .summary)
        try c.encode(selectedTweets, forKey: .selectedTweets)
        try c.encodeIfPresent(supersedes, forKey: .supersedes)
    }
}
