import Foundation

enum Endpoint: Sendable {
    case feed(tags: [String], before: String?)
    case search(query: String, limit: Int)
    case story(slug: String)
    case tweets(slug: String, offset: Int, limit: Int)
    case chain(slug: String)
    case tldr
    case trending

    static let base = URL(string: "https://api.huggingnews.com/api")!

    /// A 404 here means "nothing published yet" rather than "no such thing".
    var notFoundMeansNotYetAvailable: Bool {
        switch self { case .tldr, .trending: true; default: false }
    }

    /// Path + query, independent of credentials.
    var cacheKey: String {
        let url = request(key: nil).url!
        return url.path() + "?" + (url.query() ?? "")
    }

    func request(key: String?) -> URLRequest {
        var url = Self.base
        var items: [URLQueryItem] = []
        switch self {
        case let .feed(tags, before):
            url.append(path: "stories")
            if !tags.isEmpty { items.append(.init(name: "tags", value: tags.joined(separator: ","))) }
            if let before { items.append(.init(name: "beforeDayKey", value: before)) }
        case let .search(query, limit):
            url.append(path: "stories")
            items.append(.init(name: "query", value: query))
            items.append(.init(name: "limit", value: String(min(max(limit, 1), 50))))
        case let .story(slug):
            url.append(path: "stories"); url.append(path: slug)
        case let .tweets(slug, offset, limit):
            url.append(path: "stories"); url.append(path: slug); url.append(path: "tweets")
            if offset > 0 { items.append(.init(name: "offset", value: String(offset))) }
            items.append(.init(name: "limit", value: String(min(max(limit, 1), 100))))
        case let .chain(slug):
            url.append(path: "stories"); url.append(path: slug); url.append(path: "chain")
        case .tldr:
            url.append(path: "tldr")
        case .trending:
            url.append(path: "trending")
        }
        if !items.isEmpty { url.append(queryItems: items) }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let key, !key.isEmpty { request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        return request
    }
}
