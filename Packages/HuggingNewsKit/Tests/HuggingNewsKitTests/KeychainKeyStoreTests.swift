import Foundation
import Testing
@testable import HuggingNewsKit

/// Uses a unique, non-synchronizable test service so the test never touches the real key or iCloud.
@Suite(.serialized) struct KeychainKeyStoreTests {
    let store = KeychainKeyStore(service: "com.davidmarcantonio.attnwire.tests.\(UUID().uuidString)", synchronizable: false)

    @Test func saveReadDeleteRoundTrip() throws {
        try store.save("abc")
        #expect(store.read() == "abc")
        try store.delete()
        #expect(store.read() == nil)
    }

    @Test func saveTrimsWhitespace() throws {
        defer { try? store.delete() }
        try store.save("  k\n")
        #expect(store.read() == "k")
    }

    @Test func saveEmptyDeletes() throws {
        try store.save("k")
        try store.save("   ")
        #expect(store.read() == nil)
    }

    @Test func saveTwiceOverwrites() throws {
        defer { try? store.delete() }
        try store.save("one")
        try store.save("two")
        #expect(store.read() == "two")
    }

    @Test func inMemoryStoreBehavesTheSame() throws {
        let mem = InMemoryKeyStore()
        try mem.save(" x ")
        #expect(mem.read() == "x")
        try mem.save("")
        #expect(mem.read() == nil)
    }
}
