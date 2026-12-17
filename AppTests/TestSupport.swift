import Foundation
import HuggingNewsKit

/// Replies in order (last reply repeats); records every request.
final class QueueTransport: HTTPTransport, @unchecked Sendable {
    enum Reply { case json(String), status(Int), error(URLError), fixture(String) }
    private let lock = NSLock()
    private var replies: [Reply]
    private(set) var urls: [URL] = []
    init(_ replies: [Reply]) { self.replies = replies }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let reply: Reply = lock.withLock {
            urls.append(request.url!)
            return replies.count > 1 ? replies.removeFirst() : replies[0]
        }
        func ok(_ d: Data, _ code: Int = 200) -> (Data, HTTPURLResponse) {
            (d, HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
        }
        switch reply {
        case .json(let s): return ok(Data(s.utf8))
        case .status(let c): return ok(Data(), c)
        case .error(let e): throw e
        case .fixture(let name):
            let url = Bundle.main.url(forResource: name, withExtension: "json")!
            return ok(try Data(contentsOf: url))
        }
    }
    var count: Int { lock.withLock { urls.count } }
    var lastQuery: [String: String] {
        lock.withLock {
            let items = URLComponents(url: urls.last!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        }
    }
}

nonisolated func story(_ slug: String, tags: [String] = [], topic: String = "ai") -> String {
    let t = tags.map { #"{"slug":"\#($0)","name":"\#($0)"}"# }.joined(separator: ",")
    return #"{"slug":"\#(slug)","title":"T \#(slug)","primaryRoutingTopic":"\#(topic)","routingTopicKeys":["\#(topic)"],"topicTags":[\#(t)]}"#
}

nonisolated func feedJSON(_ stories: [String], hasMore: Bool = false, next: String? = nil, day: String = "2026-11-28") -> String {
    let n = next.map { #","nextBeforeDayKey":"\#($0)""# } ?? ""
    return #"{"dayGroups":[{"dayKey":"\#(day)","stories":[\#(stories.joined(separator: ","))]}],"hasMore":\#(hasMore)\#(n)}"#
}

func tempCache() -> ResponseCache {
    ResponseCache(directory: FileManager.default.temporaryDirectory.appending(path: "hn-\(UUID().uuidString)"))
}

/// Replies by URL path suffix (longest match wins), so tests don't depend on request order. Records every request.
final class RouteTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private let routes: [(suffix: String, reply: QueueTransport.Reply)]
    private(set) var urls: [URL] = []
    init(_ routes: [String: QueueTransport.Reply]) {
        self.routes = routes.sorted { $0.key.count > $1.key.count }.map { ($0.key, $0.value) }
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        lock.withLock { urls.append(url) }
        guard let reply = routes.first(where: { url.path().hasSuffix($0.suffix) })?.reply else {
            return (Data(), HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!)
        }
        return try await QueueTransport([reply]).send(request)
    }

    func requests(endingWith suffix: String) -> [URL] { lock.withLock { urls.filter { $0.path().hasSuffix(suffix) } } }
}

func fixtureData(_ name: String) throws -> Data {
    try Data(contentsOf: Bundle.main.url(forResource: name, withExtension: "json")!)
}

func tweetsJSON(count: Int, total: Int) -> String {
    let items = (0..<count).map { #"{"tweetId":"t\#($0)","authorHandle":"a\#($0)","text":"tweet \#($0)"}"# }
    return #"{"total":\#(total),"sourceCount":\#(total),"truncated":false,"tweets":[\#(items.joined(separator: ","))]}"#
}

/// Answers each request through a closure, so a test can page, delay, or fail single calls.
struct ClosureTransport: HTTPTransport {
    let reply: @Sendable (URL) async throws -> Data
    init(_ reply: @escaping @Sendable (URL) async throws -> Data) { self.reply = reply }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        return (try await reply(url), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
}

extension URL {
    nonisolated func queryValue(_ name: String) -> String? {
        URLComponents(url: self, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
    }
}
