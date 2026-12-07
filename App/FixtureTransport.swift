import Foundation
import HuggingNewsKit

/// Serves bundled JSON for previews and `-UITestStubAPI` runs. Never used in production.
nonisolated struct FixtureTransport: HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url?.path() ?? ""
        let name: String
        if path.hasSuffix("/tweets") { name = "tweets" }
        else if path.hasSuffix("/chain") { name = "chain" }
        else if path.hasSuffix("/tldr") { name = "tldr" }
        else if path.hasSuffix("/trending") { name = "trending" }
        else if path.hasSuffix("/stories") { name = request.url?.query()?.contains("query=") == true ? "search" : "feed" }
        else { name = "story" }
        let url = Bundle.main.url(forResource: name, withExtension: "json")
        var data = url.flatMap { try? Data(contentsOf: $0) } ?? Data("{}".utf8)
        if name == "feed", let tags = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "tags" })?.value {
            data = Self.filterFeed(data, tags: Set(tags.split(separator: ",").map(String.init)))
        }
        return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }

    /// Keeps only stories carrying one of `tags` (like the API's `tags=` filter, without parent matching).
    static func filterFeed(_ data: Data, tags: Set<String>) -> Data {
        guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let groups = root["dayGroups"] as? [[String: Any]] else { return data }
        root["dayGroups"] = groups.compactMap { group -> [String: Any]? in
            let stories = (group["stories"] as? [[String: Any]] ?? []).filter { story in
                let slugs = (story["topicTags"] as? [[String: Any]] ?? []).compactMap { $0["slug"] as? String }
                    + (story["routingTopicKeys"] as? [String] ?? [])
                return slugs.contains(where: tags.contains)
            }
            guard !stories.isEmpty else { return nil }
            var g = group; g["stories"] = stories; return g
        }
        return (try? JSONSerialization.data(withJSONObject: root)) ?? data
    }
}
