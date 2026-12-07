import Foundation
import Testing
@testable import HuggingNewsKit

@Suite struct APIClientTests {
    func query(_ url: URL?) -> [String: String] {
        let items = URLComponents(url: url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    @Test func sendsBearerOnlyWhenKeySet() async throws {
        let t1 = try StubTransport(status: 200, fixture: "tldr")
        _ = try await APIClient(transport: t1, keyProvider: { "k" }).tldr()
        #expect(t1.lastAuth == "Bearer k")
        let t2 = try StubTransport(status: 200, fixture: "tldr")
        _ = try await APIClient(transport: t2, keyProvider: { nil }).tldr()
        #expect(t2.lastAuth == nil)
    }

    @Test func feedBuildsTagsAndCursor() async throws {
        let t = try StubTransport(status: 200, fixture: "feed")
        _ = try await APIClient(transport: t, keyProvider: { nil }).feed(tags: ["ai", "business"], before: "2026-11-25")
        #expect(t.lastURL?.path == "/api/stories")
        let q = query(t.lastURL)
        #expect(q["tags"] == "ai,business")
        #expect(q["beforeDayKey"] == "2026-11-25")
    }

    @Test func searchClampsLimit() async throws {
        let t = try StubTransport(status: 200, fixture: "search")
        let client = APIClient(transport: t, keyProvider: { nil })
        _ = try await client.search("meridian", limit: 200)
        #expect(query(t.lastURL)["limit"] == "50")
        _ = try await client.search("meridian", limit: 0)
        #expect(query(t.lastURL)["limit"] == "1")
        #expect(query(t.lastURL)["query"] == "meridian")
    }

    @Test func unauthorizedWithKeyReportsInvalidKey() async throws {
        let withKey = APIClient(transport: StubTransport([.status(401, Data())]), keyProvider: { "k" })
        await #expect(throws: APIError.invalidKey) { try await withKey.tldr() }
        let noKey = APIClient(transport: StubTransport([.status(401, Data())]), keyProvider: { nil })
        await #expect(throws: APIError.server(401)) { try await noKey.tldr() }
    }

    @Test func notFoundStoryMapsToUnavailable() async throws {
        let client = APIClient(transport: StubTransport([.status(404, Data())]), keyProvider: { nil })
        await #expect(throws: APIError.notFound) { try await client.story("nope") }
    }

    @Test func tldr404MapsToNotYetAvailable() async throws {
        let client = APIClient(transport: StubTransport([.status(404, Data())]), keyProvider: { nil })
        await #expect(throws: APIError.notYetAvailable) { try await client.tldr() }
    }

    @Test func retriesOnceOnTransportErrorNotOn4xx() async throws {
        let ok = try Fixture.data("tldr")
        let t1 = StubTransport([.error(URLError(.networkConnectionLost)), .status(200, ok)])
        _ = try await APIClient(transport: t1, keyProvider: { nil }).tldr()
        #expect(t1.callCount == 2)
        let t2 = StubTransport([.status(400, Data())])
        await #expect(throws: APIError.server(400)) { try await APIClient(transport: t2, keyProvider: { nil }).tldr() }
        #expect(t2.callCount == 1)
    }

    @Test func mapsURLErrorNotConnectedToOffline() async throws {
        let client = APIClient(transport: StubTransport([.error(URLError(.notConnectedToInternet))]), keyProvider: { nil })
        await #expect(throws: APIError.offline) { try await client.feed(tags: [], before: nil) }
    }

    @Test func decodingFailureMapsToDecoding() async throws {
        let client = APIClient(transport: StubTransport([.status(200, Data("not json".utf8))]), keyProvider: { nil })
        await #expect(throws: APIError.decoding) { try await client.tldr() }
    }

    /// Aikido 1270222739: oversized bodies are refused instead of decoded.
    @Test func oversizedResponseIsRefused() async throws {
        let huge = Data(count: APIClient.maxResponseBytes + 1)
        let client = APIClient(transport: StubTransport([.status(200, huge)]), keyProvider: { nil })
        await #expect(throws: APIError.decoding) { try await client.story("big") }
    }

    @Test func storyAndTweetsPaths() async throws {
        let t = try StubTransport(status: 200, fixture: "tweets")
        _ = try await APIClient(transport: t, keyProvider: { nil }).tweets("a-b", offset: 100, limit: 500)
        #expect(t.lastURL?.path == "/api/stories/a-b/tweets")
        #expect(query(t.lastURL)["offset"] == "100")
        #expect(query(t.lastURL)["limit"] == "100")
    }
}
