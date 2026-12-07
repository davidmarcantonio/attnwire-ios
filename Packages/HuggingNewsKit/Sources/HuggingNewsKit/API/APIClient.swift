import CryptoKit
import Foundation

public actor APIClient {
    /// Largest body we'll decode. Real responses are well under 1 MB.
    static let maxResponseBytes = 16 * 1024 * 1024

    private let transport: any HTTPTransport
    private let keyProvider: @Sendable () -> String?
    private let cache: ResponseCache?

    public init(transport: any HTTPTransport, keyProvider: @escaping @Sendable () -> String?, cache: ResponseCache? = nil) {
        self.transport = transport
        self.keyProvider = keyProvider
        self.cache = cache
    }

    // MARK: - Cache-backed reads (offline launch)

    public func cachedFeed(tags: [String], before: String?) async throws -> Cached<FeedPage> {
        try await cached(.feed(tags: tags, before: before))
    }
    public func cachedTLDR() async throws -> Cached<TLDR> {
        try await cached(.tldr)
    }
    public func cachedTrending() async throws -> Cached<[TrendingEntity]> {
        let response: Cached<TrendingResponse> = try await cached(.trending)
        return Cached(value: response.value.entities, fetchedAt: response.fetchedAt, isStale: response.isStale)
    }
    public func cachedStory(_ slug: String) async throws -> Cached<Story> {
        try await cached(.story(slug: slug))
    }

    func cached<T: Decodable & Sendable>(_ endpoint: Endpoint) async throws -> Cached<T> {
        // Partition offline copies by credential so keyed (21-day) responses are never replayed
        // anonymously or under a different key.
        let key = keyProvider()
        let cacheKey = Self.cacheScope(for: key) + "|" + endpoint.cacheKey
        do {
            let data = try await fetch(endpoint, key: key)
            let value: T = try decode(data)
            await cache?.store(data, for: cacheKey)
            return Cached(value: value, fetchedAt: .now, isStale: false)
        } catch let error as APIError where error == .offline || error == .timeout {
            guard let (data, date) = await cache?.load(for: cacheKey),
                  let value: T = try? decode(data) else { throw error }
            return Cached(value: value, fetchedAt: date, isStale: true)
        }
    }

    public func feed(tags: [String], before: String?) async throws -> FeedPage {
        try await get(.feed(tags: tags, before: before))
    }
    public func search(_ query: String, limit: Int = 50) async throws -> SearchResult {
        try await get(.search(query: query, limit: limit))
    }
    public func story(_ slug: String) async throws -> Story {
        try await get(.story(slug: slug))
    }
    public func tweets(_ slug: String, offset: Int = 0, limit: Int = 100) async throws -> TweetPage {
        try await get(.tweets(slug: slug, offset: offset, limit: limit))
    }
    public func chain(_ slug: String) async throws -> Chain {
        try await get(.chain(slug: slug))
    }
    public func tldr() async throws -> TLDR {
        try await get(.tldr)
    }
    public func trending() async throws -> [TrendingEntity] {
        let response: TrendingResponse = try await get(.trending)
        return response.entities
    }

    /// Deletes cached responses (offline copies). Saved stories live elsewhere and are kept.
    public func clearCache() async {
        await cache?.clear()
    }

    // MARK: - Plumbing

    func get<T: Decodable>(_ endpoint: Endpoint) async throws -> T {
        let data = try await fetch(endpoint)
        return try decode(data)
    }

    func decode<T: Decodable>(_ data: Data) throws -> T {
        do { return try JSONDecoder.huggingNews.decode(T.self, from: data) }
        catch { throw APIError.decoding }
    }

    /// Returns the raw body for a 2xx response, mapping every failure to `APIError`.
    func fetch(_ endpoint: Endpoint) async throws -> Data {
        try await fetch(endpoint, key: keyProvider())
    }

    func fetch(_ endpoint: Endpoint, key: String?) async throws -> Data {
        let request = endpoint.request(key: key)
        let (data, response) = try await sendWithRetry(request)
        switch response.statusCode {
        case 200..<300:
            // Refuse absurd bodies before decoding (and before they can be saved as offline snapshots).
            guard data.count <= Self.maxResponseBytes else { throw APIError.decoding }
            return data
        case 401, 403:
            throw key?.isEmpty == false ? APIError.invalidKey : APIError.server(response.statusCode)
        case 404:
            throw endpoint.notFoundMeansNotYetAvailable ? APIError.notYetAvailable : APIError.notFound
        default:
            throw APIError.server(response.statusCode)
        }
    }

    private func sendWithRetry(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            return try await transport.send(request)
        } catch let error as URLError where error.code != .cancelled {
            do { return try await transport.send(request) }
            catch let error as URLError { throw Self.map(error) }
        } catch let error as URLError {
            throw Self.map(error)
        }
    }

    /// Cache namespace for a credential: "anon", or a one-way hash of the key (the key itself never reaches disk).
    static func cacheScope(for key: String?) -> String {
        guard let key, !key.isEmpty else { return "anon" }
        return "key-" + SHA256.hash(data: Data(key.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    static func map(_ error: URLError) -> APIError {
        error.code == .timedOut ? .timeout : .offline
    }
}
