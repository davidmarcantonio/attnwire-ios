import Foundation
import HuggingNewsKit
import Testing
@testable import Attnwire

@MainActor
struct WidgetTests {
    @Test func deepLinksParse() {
        #expect(DeepLink(URL(string: "attnwire://tldr")!) == .tldr)
        #expect(DeepLink(URL(string: "attnwire://story/openai-ships-x-1a2b")!) == .story("openai-ships-x-1a2b"))
        #expect(DeepLink(URL(string: "attnwire://story/")!) == nil)
        #expect(DeepLink(URL(string: "attnwire://story/..%2Fetc")!) == nil)
        #expect(DeepLink(URL(string: "https://huggingnews.com/ai/x")!) == nil)
        #expect(DeepLink(URL(string: "attnwire://settings")!) == nil)
    }

    @Test func sharedTLDRRoundTripsAndAges() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "widget-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let old = Date.now.addingTimeInterval(-2 * 3600)
        let value = WidgetTLDR(bullets: [.init(text: "A", slug: "a")], windowEnd: nil, fetchedAt: old)
        WidgetTLDRStore.save(value, to: url)
        let loaded = try #require(WidgetTLDRStore.load(from: url))
        #expect(loaded.bullets == value.bullets)
        #expect(!loaded.isFresh())
        #expect(WidgetTLDR(bullets: value.bullets, windowEnd: nil, fetchedAt: .now).isFresh())
        #expect(loaded.sameContent(as: WidgetTLDR(bullets: value.bullets, windowEnd: nil, fetchedAt: .now)))
        #expect(!loaded.sameContent(as: nil))
    }

    @Test func appSharesTheFixtureTLDR() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "widget-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let tldr = try JSONDecoder.huggingNews.decode(TLDR.self, from: try fixtureData("tldr"))
        TLDRModel.shareWithWidget(tldr, fetchedAt: .now, url: url)
        let shared = try #require(WidgetTLDRStore.load(from: url))
        #expect(shared.bullets.first?.slug == tldr.bullets.first?.storySlug)
        #expect(shared.bullets.count == min(8, tldr.bullets.count))
    }
}

@MainActor
struct ShortcutLinkTests {
    @Test func newDeepLinksRoundTrip() {
        for link: DeepLink in [.tldr, .saved, .story("a-b-1"), .topic("ai-agents-coding"), .search("open weights & chips")] {
            #expect(DeepLink(link.url) == link)
        }
        #expect(DeepLink(URL(string: "attnwire://search?q=")!) == nil)
        #expect(DeepLink(URL(string: "attnwire://topic/bad%20slug")!) == nil)
    }

    @Test func topicQueryMatchesNamesAndSlugs() async throws {
        let byName = try await TopicQuery().entities(matching: "agents")
        #expect(byName.contains { $0.id == "ai-agents-coding" })
        let byID = try await TopicQuery().entities(for: ["robotics"])
        #expect(byID.first?.name == "Robotics")
    }

    @Test func spotlightItemUsesTitleAndSlug() {
        let item = SavedStory(slug: "s-1", title: "A saved story", snapshot: nil)
        let searchable = SpotlightIndex.searchable(item)
        #expect(searchable.uniqueIdentifier == "s-1")
        #expect(searchable.attributeSet.title == "A saved story")
        #expect(searchable.domainIdentifier == SpotlightIndex.domain)
    }
}
