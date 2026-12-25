import Foundation
import HuggingNewsKit
import Testing
@testable import Attnwire

@MainActor
struct StoryPagesTests {
    let slugs = ["a", "b", "c"]

    @Test func neighbourStepsThroughTheList() {
        #expect(StoryPages.neighbour(of: "a", by: 1, in: slugs) == "b")
        #expect(StoryPages.neighbour(of: "c", by: -1, in: slugs) == "b")
        #expect(StoryPages.neighbour(of: "a", by: 2, in: slugs) == "c")
    }

    @Test func neighbourStopsAtBothEnds() {
        #expect(StoryPages.neighbour(of: "a", by: -1, in: slugs) == nil)
        #expect(StoryPages.neighbour(of: "c", by: 1, in: slugs) == nil)
        #expect(StoryPages.neighbour(of: "missing", by: 1, in: slugs) == nil)
        #expect(StoryPages.neighbour(of: "a", by: 1, in: []) == nil)
    }

    @Test func snapshotKeepsTheFeedOrder() throws {
        let stories = try feed()
        #expect(stories.count > 3)
        let pages = StoryPages.snapshot(stories, opening: stories[2])
        #expect(pages.map(\.slug) == stories.map(\.slug))
    }

    /// A story listed twice would be two pages with one identity.
    @Test func snapshotDropsRepeats() throws {
        let stories = try feed()
        let pages = StoryPages.snapshot([stories[0], stories[1], stories[0], stories[2]], opening: stories[1])
        #expect(pages.map(\.slug) == [stories[0], stories[1], stories[2]].map(\.slug))
    }

    /// A story the list no longer holds (a filter changed under it) still opens, alone.
    @Test func snapshotOfAStoryOutsideTheListIsJustThatStory() throws {
        let stories = try feed()
        #expect(StoryPages.snapshot(Array(stories.dropFirst()), opening: stories[0]).map(\.slug) == [stories[0].slug])
        #expect(StoryPages.snapshot([], opening: stories[0]).map(\.slug) == [stories[0].slug])
    }

    private func feed() throws -> [StorySummary] {
        try JSONDecoder.huggingNews.decode(FeedPage.self, from: fixtureData("feed")).dayGroups.flatMap(\.stories)
    }
}
