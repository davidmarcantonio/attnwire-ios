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

    // MARK: - Refresh

    /// Three days on the first page, then one page per earlier day.
    private func pagedFeed() -> ClosureTransport {
        ClosureTransport { url in
            switch url.queryValue("beforeDayKey") {
            case nil: Data(feedJSON([story("a")], hasMore: true, next: "2026-11-27").utf8)
            case "2026-11-27": Data(feedJSON([story("b")], hasMore: true, next: "2026-11-26", day: "2026-11-27").utf8)
            default: Data(feedJSON([story("c")], hasMore: false, day: "2026-11-26").utf8)
            }
        }
    }

    private func keyed(_ t: some HTTPTransport) -> FeedModel {
        FeedModel(api: APIClient(transport: t, keyProvider: { "k" }), hasKey: { true }, mutedTags: { [] })
    }

    /// Coming back to the app refreshes the feed; the earlier days the reader scrolled to must stay.
    @Test func refreshKeepsEarlierDaysAlreadyLoaded() async {
        let m = keyed(pagedFeed())
        await m.refresh()
        await m.loadMore()
        #expect(m.dayGroups.map(\.dayKey) == ["2026-11-28", "2026-11-27"])
        await m.refresh()
        #expect(m.dayGroups.map(\.dayKey) == ["2026-11-28", "2026-11-27"])
        // Paging carries on from the earliest day, not from the first page.
        await m.loadMore()
        #expect(m.dayGroups.map(\.dayKey) == ["2026-11-28", "2026-11-27", "2026-11-26"])
        #expect(m.footer == .none)
    }

    /// After a long absence the first page no longer meets the old days; keeping them would hide a gap.
    @Test func refreshDropsEarlierDaysThatNoLongerConnect() async {
        let t = QueueTransport([
            .json(feedJSON([story("a")], hasMore: true, next: "2026-11-28")),
            .json(feedJSON([story("z")], hasMore: true, next: "2026-12-09", day: "2026-12-09")),
        ])
        let m = keyed(t)
        await m.refresh()
        await m.refresh()
        #expect(m.dayGroups.map(\.dayKey) == ["2026-12-09"])
    }

    @Test func changingTopicDropsTheOldTopicsDays() async {
        let m = keyed(pagedFeed())
        await m.refresh()
        await m.loadMore()
        m.selectedTags = ["business"]
        await m.refresh()
        #expect(m.dayGroups.map(\.dayKey) == ["2026-11-28"])
    }

    /// Two quick topic changes: the first answer arrives last and must not replace the second.
    @Test func slowAnswerForAnEarlierTopicIsIgnored() async {
        let t = ClosureTransport { url in
            let tag = url.queryValue("tags") ?? ""
            if tag == "slow" { try await Task.sleep(for: .milliseconds(300)) }
            return Data(feedJSON([story(tag)]).utf8)
        }
        let m = keyed(t)
        m.selectedTags = ["slow"]
        async let first: Void = m.refresh()
        try? await Task.sleep(for: .milliseconds(50))
        m.selectedTags = ["quick"]
        await m.refresh()
        #expect(m.isLoading == false)
        await first
        #expect(m.dayGroups.flatMap(\.stories).map(\.slug) == ["quick"])
        #expect(m.isLoading == false)
    }

    /// Earlier days asked for under one topic must not land in the next topic's feed.
    @Test func lateEarlierDaysForAnotherTopicAreIgnored() async {
        let t = ClosureTransport { url in
            if url.queryValue("beforeDayKey") != nil {
                try await Task.sleep(for: .milliseconds(300))
                return Data(feedJSON([story("old-topic")], day: "2026-11-27").utf8)
            }
            return Data(feedJSON([story("a")], hasMore: true, next: "2026-11-27").utf8)
        }
        let m = keyed(t)
        await m.refresh()
        async let more: Void = m.loadMore()
        try? await Task.sleep(for: .milliseconds(50))
        m.selectedTags = ["business"]
        await m.refresh()
        await more
        #expect(m.dayGroups.map(\.dayKey) == ["2026-11-28"])
        #expect(m.footer == .loadMore)
    }
}
