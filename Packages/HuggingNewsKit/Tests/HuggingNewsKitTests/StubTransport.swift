import Foundation
@testable import HuggingNewsKit

final class StubTransport: HTTPTransport, @unchecked Sendable {
    enum Reply { case status(Int, Data), error(URLError) }
    private let lock = NSLock()
    private var replies: [Reply]
    private(set) var requests: [URLRequest] = []

    init(_ replies: [Reply]) { self.replies = replies }
    convenience init(status: Int, fixture: String) throws {
        self.init([.status(status, try Fixture.data(fixture))])
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let reply: Reply = lock.withLock {
            requests.append(request)
            return replies.count > 1 ? replies.removeFirst() : replies[0]
        }
        switch reply {
        case .error(let e): throw e
        case .status(let code, let data):
            return (data, HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
        }
    }

    var callCount: Int { lock.withLock { requests.count } }
    var lastURL: URL? { lock.withLock { requests.last?.url } }
    var lastAuth: String? { lock.withLock { requests.last?.value(forHTTPHeaderField: "Authorization") } }
}
