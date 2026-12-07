import Foundation
import Testing
@testable import HuggingNewsKit

@Suite struct ResponseCacheTests {
    func tempDir() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "hn-cache-\(UUID().uuidString)")
    }

    @Test func storesAndLoadsRoundTrip() async throws {
        let cache = ResponseCache(directory: tempDir())
        await cache.store(Data("hello".utf8), for: "/api/tldr")
        let loaded = try #require(await cache.load(for: "/api/tldr"))
        #expect(String(decoding: loaded.0, as: UTF8.self) == "hello")
        #expect(abs(loaded.1.timeIntervalSinceNow) < 5)
    }

    @Test func returnsCachedFeedWhenOffline() async throws {
        let cache = ResponseCache(directory: tempDir())
        let feed = try Fixture.data("feed")
        let t = StubTransport([.status(200, feed), .error(URLError(.notConnectedToInternet))])
        let client = APIClient(transport: t, keyProvider: { nil }, cache: cache)
        let fresh = try await client.cachedFeed(tags: [], before: nil)
        #expect(fresh.isStale == false)
        let offline = try await client.cachedFeed(tags: [], before: nil)
        #expect(offline.isStale == true)
        #expect(offline.value.dayGroups.first?.stories.map(\.slug) == fresh.value.dayGroups.first?.stories.map(\.slug))
    }

    @Test func offlineWithNoCacheThrowsOffline() async throws {
        let client = APIClient(transport: StubTransport([.error(URLError(.notConnectedToInternet))]), keyProvider: { nil }, cache: ResponseCache(directory: tempDir()))
        await #expect(throws: APIError.offline) { try await client.cachedFeed(tags: [], before: nil) }
    }

    @Test func clearRemovesEverything() async throws {
        let cache = ResponseCache(directory: tempDir())
        await cache.store(Data("x".utf8), for: "a")
        await cache.clear()
        #expect(await cache.load(for: "a") == nil)
    }

    @Test func differentQueriesCacheSeparately() async throws {
        let cache = ResponseCache(directory: tempDir())
        let t = StubTransport([.status(200, try Fixture.data("feed"))])
        let client = APIClient(transport: t, keyProvider: { nil }, cache: cache)
        _ = try await client.cachedFeed(tags: ["ai"], before: nil)
        let noTagKey = Endpoint.feed(tags: [], before: nil).cacheKey
        #expect(await cache.load(for: noTagKey) == nil)
    }

    /// Aikido 1270222723: a keyed response must not be replayed offline after the key is removed or replaced.
    @Test func keyedResponsesAreNotReplayedAnonymouslyOrUnderAnotherKey() async throws {
        let cache = ResponseCache(directory: tempDir())
        let keys = InMemoryKeyStore("key-a")
        let t = StubTransport([.status(200, try Fixture.data("feed")), .error(URLError(.notConnectedToInternet))])
        let client = APIClient(transport: t, keyProvider: { keys.read() }, cache: cache)
        _ = try await client.cachedFeed(tags: [], before: nil)

        try keys.delete()
        await #expect(throws: APIError.offline) { try await client.cachedFeed(tags: [], before: nil) }
        try keys.save("key-b")
        await #expect(throws: APIError.offline) { try await client.cachedFeed(tags: [], before: nil) }
        try keys.save("key-a")
        #expect(try await client.cachedFeed(tags: [], before: nil).isStale == true)
    }

    @Test func cacheScopeNeverContainsTheKey() {
        #expect(APIClient.cacheScope(for: nil) == "anon")
        #expect(APIClient.cacheScope(for: "") == "anon")
        let scope = APIClient.cacheScope(for: "secret-key")
        #expect(!scope.contains("secret"))
        #expect(scope != APIClient.cacheScope(for: "other-key"))
    }
}
