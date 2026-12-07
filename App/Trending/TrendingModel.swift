import Foundation
import HuggingNewsKit
import Observation

@Observable final class TrendingModel {
    enum State: Equatable { case loading, loaded, notYetAvailable, offline, failed }

    private(set) var entities: [TrendingEntity] = []
    private(set) var state: State = .loading
    private(set) var isStale = false
    @ObservationIgnored private let api: APIClient

    init(api: APIClient) { self.api = api }

    func load() async {
        do {
            let result = try await api.cachedTrending()
            entities = result.value
            isStale = result.isStale
            state = .loaded
        } catch APIError.notYetAvailable {
            state = .notYetAvailable
        } catch APIError.offline, APIError.timeout {
            state = entities.isEmpty ? .offline : .loaded
        } catch {
            state = entities.isEmpty ? .failed : .loaded
        }
    }

    /// Loads each story an entity points to, in order. Slugs that 404 (replaced stories) are skipped, never fatal.
    static func stories(for slugs: [String], api: APIClient) async -> [StorySummary] {
        let loaded = await withTaskGroup(of: (Int, StorySummary?).self) { group in
            for (i, slug) in slugs.enumerated() {
                group.addTask { (i, try? await api.story(slug).summary) }
            }
            var out: [(Int, StorySummary)] = []
            for await (i, s) in group { if let s { out.append((i, s)) } }
            return out.sorted { $0.0 < $1.0 }.map(\.1)
        }
        var seen = Set<String>()
        return loaded.filter { seen.insert($0.slug).inserted }
    }
}
