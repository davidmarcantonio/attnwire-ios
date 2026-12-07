import CryptoKit
import Foundation

/// Last-good-response store for offline launch. One file per request key.
public actor ResponseCache {
    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// Default location under the user's Caches directory.
    public static func standard() -> ResponseCache {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return ResponseCache(directory: base.appending(path: "HNResponses"))
    }

    public func store(_ data: Data, for key: String) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: file(for: key), options: .atomic)
    }

    public func load(for key: String) -> (Data, Date)? {
        let url = file(for: key)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
        return (data, date)
    }

    public func clear() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func file(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: digest)
    }
}

public struct Cached<Value: Sendable>: Sendable {
    public var value: Value
    public var fetchedAt: Date
    public var isStale: Bool
}
