import Foundation
import HuggingNewsKit
import Testing
@testable import Attnwire

@MainActor
struct FeedModelTests {
    func model(_ t: QueueTransport, key: Bool = false, muted: [String] = [], cache: ResponseCache? = nil) -> FeedModel {
        FeedModel(api: APIClient(transport: t, keyProvider: { key ? "k" : nil }, cache: cache),
                  hasKey: { key }, mutedTags: { muted })
    }

    @Test func mutedTagsHiddenFromFeed() async {
        let t = QueueTransport([.json(feedJSON([story("a", tags: ["crypto"]), story("b", tags: ["ai-models"]), story("c", topic: "crypto")]))])
        let m = model(t, muted: ["crypto"])
        await m.refresh()
        #expect(m.visibleGroups.flatMap(\.stories).map(\.slug) == ["b"])
    }

    @Test func loadMoreUsesNextBeforeDayKey() async {
        let t = QueueTransport([
            .json(feedJSON([story("a")], hasMore: true, next: "2026-11-27")),
            .json(feedJSON([story("b")], hasMore: false, day: "2026-11-27")),
        ])
        let m = model(t, key: true)
        await m.refresh()
        #expect(m.footer == .loadMore)
        await m.loadMore()
        #expect(t.lastQuery["beforeDayKey"] == "2026-11-27")
        #expect(m.dayGroups.map(\.dayKey) == ["2026-11-28", "2026-11-27"])
        #expect(m.footer == .none)
    }

    @Test func loadMoreDisabledWithoutKey() async {
        let t = QueueTransport([.json(feedJSON([story("a")], hasMore: true, next: "2026-11-27"))])
        let m = model(t, key: false)
        await m.refresh()
        #expect(m.footer == .needsKey)
        await m.loadMore()
        #expect(t.count == 1)
    }

    @Test func offlineShowsCachedAndFlag() async {
        let cache = tempCache()
        let t = QueueTransport([.json(feedJSON([story("a")])), .error(URLError(.notConnectedToInternet))])
        let m = model(t, cache: cache)
        await m.refresh()
        #expect(m.isOffline == false)
        await m.refresh()
        #expect(m.isOffline == true)
        #expect(m.dayGroups.flatMap(\.stories).map(\.slug) == ["a"])
    }

    @Test func offlineWithNoCacheShowsErrorNotSpinner() async {
        let t = QueueTransport([.error(URLError(.notConnectedToInternet))])
        let m = model(t, cache: tempCache())
        await m.refresh()
        #expect(m.isLoading == false)
        #expect(m.error == .offline)
    }

    @Test func tagFilterIsSentToAPI() async {
        let t = QueueTransport([.json(feedJSON([story("a")]))])
        let m = model(t)
        m.selectedTags = ["ai-open-models"]
        await m.refresh()
        #expect(t.lastQuery["tags"] == "ai-open-models")
    }
}
