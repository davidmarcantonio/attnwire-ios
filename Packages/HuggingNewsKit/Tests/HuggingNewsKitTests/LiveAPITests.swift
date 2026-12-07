import Foundation
import Testing
@testable import HuggingNewsKit

@Suite(.enabled(if: ProcessInfo.processInfo.environment["LIVE_API"] == "1"))
struct LiveAPITests {
    let client = APIClient(transport: URLSessionTransport(), keyProvider: { nil })

    @Test func allEndpointsDecodeAgainstProduction() async throws {
        let feed = try await client.feed(tags: [], before: nil)
        let slug = try #require(feed.dayGroups.first?.stories.first?.slug)
        _ = try await client.story(slug)
        _ = try await client.tweets(slug)
        _ = try await client.chain(slug)
        _ = try await client.search("ai")
        _ = try await client.trending()
        _ = try await client.tldr()
    }
}
