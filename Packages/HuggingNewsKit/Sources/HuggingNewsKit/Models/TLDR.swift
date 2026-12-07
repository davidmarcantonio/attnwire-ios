import Foundation

public struct TLDRBullet: Codable, Hashable, Identifiable, Sendable {
    public var id: String { storySlug + text }
    public var text: String
    public var storySlug: String
    public var routingTopicKeys: [String]

    enum CodingKeys: String, CodingKey { case text, storySlug, routingTopicKeys }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decode(String.self, forKey: .text)
        storySlug = try c.decode(String.self, forKey: .storySlug)
        routingTopicKeys = c.lossy([String].self, forKey: .routingTopicKeys)
    }
}

public struct TLDR: Decodable, Sendable {
    public var windowStart: Date?
    public var windowEnd: Date?
    public var bullets: [TLDRBullet]

    enum CodingKeys: String, CodingKey { case windowStart, windowEnd, bullets }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        windowStart = c.value(Date.self, .windowStart)
        windowEnd = c.value(Date.self, .windowEnd)
        bullets = c.lossy([TLDRBullet].self, forKey: .bullets)
    }
}
