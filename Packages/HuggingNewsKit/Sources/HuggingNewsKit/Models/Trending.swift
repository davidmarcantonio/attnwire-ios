import Foundation

public struct TrendingEntity: Codable, Hashable, Identifiable, Sendable {
    public var id: String { hubKey ?? entityText }
    public var entityText: String
    public var storyCount: Int
    public var storySlugs: [String]
    public var hubKey: String?

    enum CodingKeys: String, CodingKey { case entityText, storyCount, storySlugs, hubKey }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entityText = try c.decode(String.self, forKey: .entityText)
        storySlugs = c.lossy([String].self, forKey: .storySlugs)
        storyCount = c.value(Int.self, .storyCount) ?? storySlugs.count
        hubKey = c.value(String.self, .hubKey)
    }
}

public struct TrendingResponse: Decodable, Sendable {
    public var entities: [TrendingEntity]
    enum CodingKeys: String, CodingKey { case entities }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entities = c.lossy([TrendingEntity].self, forKey: .entities)
    }
}
