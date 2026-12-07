import Foundation
import Testing
@testable import HuggingNewsKit

@Suite struct ModelDecodingTests {
    let decoder = JSONDecoder.huggingNews

    @Test func decodesFeedFixture() throws {
        let page = try decoder.decode(FeedPage.self, from: Fixture.data("feed"))
        #expect(page.dayGroups.count >= 1)
        let first = try #require(page.dayGroups.first?.stories.first)
        #expect(!first.slug.isEmpty)
        #expect(!first.title.isEmpty)
    }

    @Test func decodesStoryFixture() throws {
        let story = try decoder.decode(Story.self, from: Fixture.data("story"))
        #expect(story.body != nil)
        #expect(!story.selectedTweets.isEmpty)
        #expect(!story.summary.slug.isEmpty)
    }

    @Test func storyRoundTripsThroughSnapshotEncoding() throws {
        let story = try decoder.decode(Story.self, from: Fixture.data("story"))
        let data = try JSONEncoder.huggingNews.encode(story)
        let again = try decoder.decode(Story.self, from: data)
        #expect(again.summary.slug == story.summary.slug)
        #expect(again.summary.title == story.summary.title)
        #expect(again.body == story.body)
        #expect(again.selectedTweets.map(\.id) == story.selectedTweets.map(\.id))
        #expect(again.selectedTweets.first?.url == story.selectedTweets.first?.url)
        #expect(again.supersedes?.slug == story.supersedes?.slug)
        #expect(again.summary.publishedAt != nil)
    }

    @Test func decodesTweetsChainTLDRTrendingSearch() throws {
        let tweets = try decoder.decode(TweetPage.self, from: Fixture.data("tweets"))
        #expect(!tweets.tweets.isEmpty)
        let chain = try decoder.decode(Chain.self, from: Fixture.data("chain"))
        #expect(!chain.stories.isEmpty)
        let tldr = try decoder.decode(TLDR.self, from: Fixture.data("tldr"))
        #expect(!tldr.bullets.isEmpty)
        let trending = try decoder.decode(TrendingResponse.self, from: Fixture.data("trending"))
        #expect(!trending.entities.isEmpty)
        let search = try decoder.decode(SearchResult.self, from: Fixture.data("search"))
        #expect(search.query == "meridian")
    }

    @Test func decodesWhenOptionalFieldsMissing() throws {
        let s = try decoder.decode(StorySummary.self, from: Data(#"{"slug":"a","title":"T"}"#.utf8))
        #expect(s.tweetCount == 0)
        #expect(s.tickers.isEmpty)
        #expect(s.primaryRoutingTopic == nil)
        #expect(s.isSuperseded == false)
    }

    @Test func skipsUndecodableStory() throws {
        let json = #"{"dayKey":"2026-11-28","stories":[{"slug":"a","title":"T"},{"title":5}]}"#
        let group = try decoder.decode(DayGroup.self, from: Data(json.utf8))
        #expect(group.stories.count == 1)
    }

    /// Aikido 1270222735: null, scalar and nested-array elements used to leave the cursor in place and hang.
    @Test func skipsNullScalarAndArrayElementsWithoutHanging() throws {
        let json = #"[null,{"slug":"a","title":"T"},5,"x",true,[1,2],{"title":5},{"slug":"b","title":"U"}]"#
        let lossy = try decoder.decode(LossyArray<StorySummary>.self, from: Data(json.utf8))
        #expect(lossy.elements.map(\.slug) == ["a", "b"])
    }

    @Test func ignoresUnknownFields() throws {
        let s = try decoder.decode(StorySummary.self, from: Data(#"{"slug":"a","title":"T","newField":{}}"#.utf8))
        #expect(s.slug == "a")
    }

    @Test func parsesFractionalAndPlainISODates() throws {
        let a = try decoder.decode(StorySummary.self, from: Data(#"{"slug":"a","title":"T","publishedAt":"2026-11-28T15:51:26.171Z"}"#.utf8))
        let b = try decoder.decode(StorySummary.self, from: Data(#"{"slug":"a","title":"T","publishedAt":"2026-11-28T15:51:26Z"}"#.utf8))
        #expect(a.publishedAt != nil)
        #expect(b.publishedAt != nil)
    }

    @Test func webURLUsesPrimaryTopic() throws {
        let a = try decoder.decode(StorySummary.self, from: Data(#"{"slug":"x","title":"T","primaryRoutingTopic":"ai"}"#.utf8))
        #expect(a.webURL.absoluteString == "https://huggingnews.com/ai/x")
        let b = try decoder.decode(StorySummary.self, from: Data(#"{"slug":"x","title":"T"}"#.utf8))
        #expect(b.webURL.absoluteString == "https://huggingnews.com/x")
    }
}
