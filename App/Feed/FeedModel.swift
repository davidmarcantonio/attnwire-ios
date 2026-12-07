import Foundation
import HuggingNewsKit
import Observation

@Observable final class FeedModel {
    enum Footer: Equatable { case none, loadMore, loadingMore, needsKey }

    private(set) var dayGroups: [DayGroup] = []
    private(set) var isLoading = false
    private(set) var isOffline = false
    private(set) var lastUpdated: Date?
    private(set) var footer: Footer = .none
    private(set) var error: APIError?
    var selectedTags: Set<String> = []

    @ObservationIgnored private let api: APIClient
    @ObservationIgnored private let hasKey: () -> Bool
    @ObservationIgnored private let mutedTags: () -> [String]
    @ObservationIgnored private var nextCursor: String?
    @ObservationIgnored private var hasMore = false

    init(api: APIClient, hasKey: @escaping () -> Bool, mutedTags: @escaping () -> [String]) {
        self.api = api
        self.hasKey = hasKey
        self.mutedTags = mutedTags
    }

    /// Day groups with muted topics removed (client-side). Empty days are dropped.
    var visibleGroups: [DayGroup] {
        let muted = Set(mutedTags())
        guard !muted.isEmpty else { return dayGroups }
        return dayGroups.compactMap { group in
            var g = group
            g.stories = group.stories.filter { !$0.matches(any: muted) }
            return g.stories.isEmpty ? nil : g
        }
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await api.cachedFeed(tags: tags, before: nil)
            dayGroups = result.value.dayGroups
            isOffline = result.isStale
            lastUpdated = result.fetchedAt
            error = nil
            apply(result.value)
        } catch let e as APIError {
            error = e
            isOffline = (e == .offline || e == .timeout)
            updateFooter()
        } catch {
            self.error = .offline
        }
    }

    func loadMore() async {
        guard hasKey(), hasMore, let cursor = nextCursor, footer != .loadingMore else { return }
        footer = .loadingMore
        do {
            let page = try await api.feed(tags: tags, before: cursor)
            let known = Set(dayGroups.map(\.dayKey))
            dayGroups += page.dayGroups.filter { !known.contains($0.dayKey) }
            apply(page)
        } catch {
            updateFooter()
        }
    }

    private var tags: [String] { selectedTags.sorted() }

    private func apply(_ page: FeedPage) {
        hasMore = page.hasMore
        nextCursor = page.nextBeforeDayKey
        updateFooter()
    }

    private func updateFooter() {
        footer = !hasKey() ? .needsKey : (hasMore && nextCursor != nil ? .loadMore : .none)
    }
}

extension StorySummary {
    func matches(any tags: Set<String>) -> Bool {
        if let p = primaryRoutingTopic, tags.contains(p) { return true }
        if routingTopicKeys.contains(where: tags.contains) { return true }
        return topicTags.contains { tags.contains($0.slug) }
    }
}

/// Topic tags the site exposes. The AI taxonomy is from huggingnews.com/SKILL.md (v0.0.5, 2026-12-02); `more` are
/// cross-cutting tags seen on live stories' `topicTags`. Any slug works with `/api/stories?tags=`; there's no tag-list endpoint.
nonisolated enum KnownTags {
    typealias Tag = (slug: String, name: String)

    /// Parents first, each followed by its children (a parent tag also matches its children's stories).
    static let ai: [Tag] = [
        ("ai-modeling", "Modeling"), ("ai-model-releases", "Model Releases"), ("ai-open-models", "Open Models"),
        ("ai-research-evals", "Research & Evals"),
        ("ai-products", "AI Products"), ("ai-agents-coding", "Agents & Coding"),
        ("ai-enterprise-tools", "Enterprise AI"), ("ai-generative-media", "Generative Media"),
        ("ai-infrastructure", "Infrastructure"), ("ai-compute-chips", "Compute & Chips"),
        ("ai-inference-platforms", "Inference"),
        ("ai-governance", "Governance"), ("ai-policy-regulation", "Policy & Regulation"),
        ("ai-legal-safety", "Legal & Safety"),
        ("ai-fundraising", "AI Funding"), ("ai-sector-impact", "Industry Impact"),
    ]

    static let more: [Tag] = [
        ("business", "Business"), ("tech", "Tech"), ("world", "World"), ("politics", "Politics"),
        ("stocks", "Stocks"), ("cybersecurity", "Cybersecurity"), ("robotics", "Robotics"), ("science", "Science"),
        ("mergers-acquisitions", "Mergers & Acquisitions"), ("vc", "VC"), ("fintech", "Fintech"),
        ("company-earnings", "Company Earnings"), ("macroeconomics", "Macroeconomics"), ("law", "Law"),
        ("china", "China"), ("europe", "Europe"),
    ]

    static let all: [Tag] = ai + more

    /// The taxonomy's top-level AI tags; every other `ai-` tag is one of their children.
    static let aiParents: Set<String> = ["ai-modeling", "ai-products", "ai-infrastructure", "ai-governance",
                                         "ai-fundraising", "ai-sector-impact"]
    static func isChild(_ slug: String) -> Bool { ai.contains { $0.slug == slug } && !aiParents.contains(slug) }

    /// Site name for known slugs, otherwise a readable form of the slug ("us-foreign-policy" → "US foreign policy").
    static func name(_ slug: String) -> String { all.first { $0.slug == slug }?.name ?? TopicName.display(slug) }
}
