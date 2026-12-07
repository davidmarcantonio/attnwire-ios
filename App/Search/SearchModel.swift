import Foundation
import HuggingNewsKit
import Observation

@Observable final class SearchModel {
    private(set) var results: [StorySummary] = []
    private(set) var isSearching = false
    private(set) var truncated = false
    private(set) var error: APIError?
    private(set) var lastQuery = ""
    @ObservationIgnored private let api: APIClient
    @ObservationIgnored private let debounce: Duration

    init(api: APIClient, debounce: Duration = .milliseconds(400)) {
        self.api = api
        self.debounce = debounce
    }

    /// Call from `.task(id: query)`: SwiftUI cancels the previous call when the query changes, so only the
    /// last change within `debounce` reaches the network.
    func run(query raw: String) async {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            results = []; truncated = false; error = nil; lastQuery = ""; isSearching = false
            return
        }
        do { try await Task.sleep(for: debounce) } catch { return }
        isSearching = true
        defer { isSearching = false }
        do {
            let result = try await api.search(query, limit: 50)
            guard !Task.isCancelled else { return }
            results = result.stories
            truncated = result.truncated
            error = nil
            lastQuery = query
        } catch let e as APIError {
            guard !Task.isCancelled else { return }
            error = e
            lastQuery = query
        } catch {}
    }
}
