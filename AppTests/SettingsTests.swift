import Foundation
import HuggingNewsKit
import SwiftData
import Testing
import UIKit
@testable import Attnwire

@MainActor
struct SettingsTests {
    func env(_ replies: [QueueTransport.Reply], key: String? = nil, store: (any KeyStore)? = nil) throws -> AppEnvironment {
        let container = try ModelContainer.app(inMemory: true)
        let store = store ?? InMemoryKeyStore(key)
        let api = APIClient(transport: QueueTransport(replies), keyProvider: { store.read() })
        return AppEnvironment(api: api, keyStore: store, prefs: Preferences(context: container.mainContext), container: container, isPreview: true)
    }

    @Test func validatingKeySetsStatus() async throws {
        let good = try env([.fixture("tldr")])
        await good.setKey("  good-key \n")
        #expect(good.keyStatus == .valid)
        #expect(good.keyStore.read() == "good-key")

        let bad = try env([.status(401)])
        await bad.setKey("bad-key")
        #expect(bad.keyStatus == .invalid)
        #expect(bad.keyStore.read() == "bad-key")   // kept so it can be fixed
    }

    @Test func offlineDoesNotMarkKeyInvalid() async throws {
        let e = try env([.error(URLError(.notConnectedToInternet))])
        await e.setKey("k")
        #expect(e.keyStatus == .valid)
    }

    @Test func removeKeyReturnsToAnonymous() async throws {
        let e = try env([.fixture("tldr")], key: "k")
        #expect(e.keyStatus == .valid)
        e.removeKey()
        #expect(e.keyStatus == .anonymous)
        #expect(e.keyStore.read() == nil)
    }

    @Test func alternateIconNamesExistInBundle() {
        let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any]
        let alternates = (icons?["CFBundleAlternateIcons"] as? [String: Any]).map { Set($0.keys) } ?? []
        let wanted = Set(PreferencesValues.AppIcon.allCases.compactMap(\.alternateName))
        #expect(wanted.isSubset(of: alternates), "Missing alternate icons: \(wanted.subtracting(alternates))")
    }

    @Test func everyIconHasAPickerPreview() {
        for icon in PreferencesValues.AppIcon.allCases {
            #expect(UIImage(named: icon.previewName) != nil, "No preview image for \(icon)")
        }
    }

    @Test func iCloudToggleWritesLaunchDefault() async throws {
        let e = try env([.fixture("tldr")])
        e.setICloudSync(false)
        #expect(UserDefaults.standard.bool(forKey: AppLinks.iCloudDefaultsKey) == false)
        #expect(e.iCloudSync == false)
        e.setICloudSync(true)
        #expect(UserDefaults.standard.bool(forKey: AppLinks.iCloudDefaultsKey) == true)
        #expect(e.iCloudSync == true)
        // Aikido 1270222729: another device syncing "Off" must not change what this device reports or launches with.
        e.prefs.values.iCloudSync = false
        #expect(e.iCloudSync == true)
        #expect(AppEnvironment.iCloudLaunchDefault == true)
    }

    /// Aikido 1270222732: a failed Keychain delete must not report anonymous while requests still send the key.
    @Test func failedKeyRemovalKeepsStatusAndReportsError() async throws {
        let store = FailingKeyStore("k")
        let e = try env([.fixture("tldr")], store: store)
        store.failDelete = true
        e.removeKey()
        #expect(e.keyStatus == .valid)
        #expect(e.keyError != nil)
        store.failDelete = false
        e.removeKey()
        #expect(e.keyStatus == .anonymous)
        #expect(e.keyError == nil)
    }

    @Test func failedKeySaveDoesNotActivateKey() async throws {
        let store = FailingKeyStore(nil)
        let e = try env([.fixture("tldr")], store: store)
        store.failSave = true
        await e.setKey("new-key")
        #expect(e.keyStatus == .anonymous)
        #expect(e.keyError != nil)
        #expect(store.read() == nil)
    }
}

struct StubKeychainError: Error {}

/// Key store whose writes can be made to fail, like a locked or misbehaving Keychain.
final class FailingKeyStore: KeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var value: String?
    private var _failSave = false, _failDelete = false
    var failSave: Bool { get { lock.withLock { _failSave } } set { lock.withLock { _failSave = newValue } } }
    var failDelete: Bool { get { lock.withLock { _failDelete } } set { lock.withLock { _failDelete = newValue } } }

    init(_ value: String?) { self.value = value }
    func read() -> String? { lock.withLock { value } }
    func save(_ key: String) throws {
        if failSave { throw StubKeychainError() }
        lock.withLock { value = key }
    }
    func delete() throws {
        if failDelete { throw StubKeychainError() }
        lock.withLock { value = nil }
    }
}
