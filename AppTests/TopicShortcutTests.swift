import Foundation
import SwiftData
import Testing
@testable import Attnwire

@MainActor
struct TopicShortcutTests {
    @Test func knownTagsCoverTheSiteTaxonomy() {
        // huggingnews.com/SKILL.md v0.0.5 AI topic slugs.
        let documented = ["ai-fundraising", "ai-modeling", "ai-model-releases", "ai-open-models", "ai-research-evals",
                          "ai-products", "ai-agents-coding", "ai-enterprise-tools", "ai-generative-media",
                          "ai-infrastructure", "ai-compute-chips", "ai-inference-platforms", "ai-governance",
                          "ai-policy-regulation", "ai-legal-safety", "ai-sector-impact"]
        #expect(Set(KnownTags.ai.map(\.slug)) == Set(documented))
        #expect(Set(KnownTags.all.map(\.slug)).count == KnownTags.all.count, "duplicate slugs")
        #expect(KnownTags.aiParents.isSubset(of: Set(documented)))
        #expect(KnownTags.isChild("ai-compute-chips") && !KnownTags.isChild("ai-infrastructure") && !KnownTags.isChild("business"))
    }

    @Test func unknownTagsGetReadableNames() {
        #expect(KnownTags.name("ai-compute-chips") == "Compute & Chips")
        #expect(KnownTags.name("us-foreign-policy") == "US foreign policy")
    }

    @Test func favoriteTopicsPersistInTheSyncedPreferencesRecord() throws {
        let ctx = ModelContext(try ModelContainer.app(inMemory: true))
        let prefs = Preferences(context: ctx, debounce: .zero)
        prefs.values.favoriteTags = ["ai-agents-coding", "robotics"]
        prefs.saveNow()
        #expect(Preferences(context: ctx, debounce: .zero).values.favoriteTags == ["ai-agents-coding", "robotics"])
    }

    @Test func reloadPicksUpRemoteChangesButKeepsUnsavedLocalEdits() throws {
        let ctx = ModelContext(try ModelContainer.app(inMemory: true))
        let prefs = Preferences(context: ctx, debounce: .seconds(60))
        // Another device's change arrives in the store.
        var remote = PreferencesValues(); remote.favoriteTags = ["business"]
        ctx.insert(PreferencesRecord(values: remote, updatedAt: .now.addingTimeInterval(1)))
        try ctx.save()
        prefs.reload()
        #expect(prefs.values.favoriteTags == ["business"])
        // A local edit still waiting for its debounced save isn't clobbered by a reload.
        prefs.values.favoriteTags = ["business", "robotics"]
        prefs.reload()
        #expect(prefs.values.favoriteTags == ["business", "robotics"])
    }

    @Test func fixtureFeedFiltersByTag() throws {
        let data = try fixtureData("feed")
        let filtered = FixtureTransport.filterFeed(data, tags: ["ai-compute-chips"])
        let root = try #require(JSONSerialization.jsonObject(with: filtered) as? [String: Any])
        let stories = (root["dayGroups"] as? [[String: Any]] ?? []).flatMap { $0["stories"] as? [[String: Any]] ?? [] }
        #expect(!stories.isEmpty)
        for story in stories {
            let slugs = (story["topicTags"] as? [[String: Any]] ?? []).compactMap { $0["slug"] as? String }
            #expect(slugs.contains("ai-compute-chips"))
        }
    }
}
