import Foundation
import HuggingNewsKit
import Testing
@testable import Attnwire

@MainActor
struct SearchModelTests {
    func searchJSON(_ slugs: [String], truncated: Bool = false) -> String {
        #"{"query":"q","truncated":\#(truncated),"stories":[\#(slugs.map { story($0) }.joined(separator: ","))]}"#
    }

    @Test func searchDebounces() async {
        let t = QueueTransport([.json(searchJSON(["a"]))])
        let m = SearchModel(api: APIClient(transport: t, keyProvider: { nil }), debounce: .milliseconds(300))
        // Simulate .task(id: query): each keystroke cancels the previous task before its debounce ends.
        // No sleeps between keystrokes, so the result doesn't depend on machine load.
        let first = Task { await m.run(query: "o") }
        let second = Task { await m.run(query: "op") }
        first.cancel()
        second.cancel()
        let task = Task { await m.run(query: "ope") }
        await first.value
        await second.value
        await task.value
        #expect(t.count == 1)
        #expect(t.lastQuery["query"] == "ope")
        #expect(m.results.map(\.slug) == ["a"])
    }

    @Test func emptyQueryClearsResults() async {
        let t = QueueTransport([.json(searchJSON(["a", "b"], truncated: true))])
        let m = SearchModel(api: APIClient(transport: t, keyProvider: { nil }), debounce: .zero)
        await m.run(query: "gpu")
        #expect(m.results.count == 2 && m.truncated)
        await m.run(query: "   ")
        #expect(m.results.isEmpty && !m.truncated)
        #expect(t.count == 1)
    }
}

@MainActor
struct TLDRTrendingTests {
    @Test func tldrNotYetAvailableShowsMessage() async {
        let m = TLDRModel(api: APIClient(transport: QueueTransport([.status(404)]), keyProvider: { nil }))
        await m.load()
        #expect(m.state == .notYetAvailable)
    }

    @Test func tldrLoadsBullets() async {
        let m = TLDRModel(api: APIClient(transport: QueueTransport([.fixture("tldr")]), keyProvider: { nil }))
        await m.load()
        #expect(m.state == .loaded)
        #expect(m.tldr?.bullets.count == 11)
    }

    @Test func trendingEntityOpensStoriesBySlug() async {
        let t = RouteTransport([
            "/stories/one": .json(story("one")),
            "/stories/gone": .status(404),
            "/stories/three": .json(story("three")),
        ])
        let stories = await TrendingModel.stories(for: ["one", "gone", "three"], api: APIClient(transport: t, keyProvider: { nil }))
        #expect(stories.map(\.slug) == ["one", "three"])
    }

    @Test func trendingNotYetAvailable() async {
        let m = TrendingModel(api: APIClient(transport: QueueTransport([.status(404)]), keyProvider: { nil }))
        await m.load()
        #expect(m.state == .notYetAvailable)
    }
}
