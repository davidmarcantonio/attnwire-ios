import Foundation

public protocol KeyStore: Sendable {
    func read() -> String?
    func save(_ key: String) throws
    func delete() throws
}

/// For tests and SwiftUI previews.
public final class InMemoryKeyStore: KeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var value: String?

    public init(_ value: String? = nil) { self.value = value }

    public func read() -> String? { lock.withLock { value } }
    public func save(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        lock.withLock { value = trimmed.isEmpty ? nil : trimmed }
    }
    public func delete() throws { lock.withLock { value = nil } }
}
