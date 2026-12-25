import Foundation
import HuggingNewsKit
import Observation
import SwiftData

enum KeyStatus: Equatable, Sendable { case anonymous, valid, invalid }

/// The Keychain call returned success but a read-back didn't match.
struct KeyNotPersisted: Error {}

/// App-wide dependencies, injected with `.environment(_:)`.
@Observable final class AppEnvironment {
    let api: APIClient
    let keyStore: any KeyStore
    let prefs: Preferences
    let container: ModelContainer
    var keyStatus: KeyStatus
    /// Set when the Keychain refused a save or delete; shown in Settings.
    var keyError: String?
    /// Device-local iCloud choice (UserDefaults), read before the container is built. Deliberately not synced:
    /// a synced value could say Off while this device's container is still CloudKit-backed.
    private(set) var iCloudSync: Bool
    /// Bumped when the scene becomes active; screens reload on change (CloudKit pushes aren't reliable).
    var foregroundTick = 0
    /// Search text handed over by a link or Shortcut; the Search tab takes it and clears it.
    var pendingSearch: String?

    /// Fixture-backed (previews, UI tests): never touches CloudKit.
    let isPreview: Bool

    init(api: APIClient, keyStore: any KeyStore, prefs: Preferences, container: ModelContainer, isPreview: Bool = false) {
        self.isPreview = isPreview
        self.api = api
        self.keyStore = keyStore
        self.prefs = prefs
        self.container = container
        self.keyStatus = keyStore.read() == nil ? .anonymous : .valid
        self.iCloudSync = Self.iCloudLaunchDefault
    }

    static var iCloudLaunchDefault: Bool {
        UserDefaults.standard.object(forKey: AppLinks.iCloudDefaultsKey) as? Bool ?? true
    }

    var hasKey: Bool { keyStatus != .anonymous }
    var context: ModelContext { container.mainContext }

    /// Production wiring.
    static func live() -> AppEnvironment {
        let container = (try? ModelContainer.app(iCloud: iCloudLaunchDefault)) ?? (try! ModelContainer.app(iCloud: false, inMemory: true))
        let keyStore = KeychainKeyStore()
        let api = APIClient(transport: URLSessionTransport(), keyProvider: { keyStore.read() }, cache: .standard())
        let prefs = Preferences(context: container.mainContext)
        return AppEnvironment(api: api, keyStore: keyStore, prefs: prefs, container: container)
    }

    /// Fixture-backed wiring for previews and UI tests.
    static func preview(key: String? = nil) -> AppEnvironment {
        let container = try! ModelContainer.app(iCloud: false, inMemory: true)
        let keyStore = InMemoryKeyStore(key)
        let api = APIClient(transport: FixtureTransport(), keyProvider: { keyStore.read() })
        let prefs = Preferences(context: container.mainContext)
        // UI tests: `-UITestFavoriteTopics ai-compute-chips,business` starts with those favorites.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-UITestFavoriteTopics"), args.indices.contains(i + 1) {
            prefs.values.favoriteTags = args[i + 1].split(separator: ",").map(String.init)
        }
        // `-UITestTweetsFirst` puts Tweets above Timeline; `-UITestTweetsDisplay all` starts tweets in that mode.
        if args.contains("-UITestTweetsFirst") { prefs.values.storySections = [.tweets, .timeline] }
        if let i = args.firstIndex(of: "-UITestTweetsDisplay"), args.indices.contains(i + 1),
           let display = PreferencesValues.TweetsDisplay(rawValue: args[i + 1]) {
            prefs.values.tweetsDisplay = display
        }
        // `-UITestMarkReadOnScroll` starts with Mark as Read set to scrolling past.
        if args.contains("-UITestMarkReadOnScroll") { prefs.values.markRead = .onScrollPast }
        return AppEnvironment(api: api, keyStore: keyStore, prefs: prefs, container: container, isPreview: true)
    }

    // MARK: - API key

    /// Saves the key, then checks it with a cheap keyed call. A rejected key is kept so it can be corrected.
    /// Status only changes once the Keychain holds exactly this key (requests read the Keychain directly).
    func setKey(_ raw: String) async {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { removeKey(); return }
        do {
            try keyStore.save(key)
            guard keyStore.read() == key else { throw KeyNotPersisted() }
        } catch {
            keyError = Self.keychainMessage("save", error)
            return
        }
        keyError = nil
        keyStatus = .valid
        await validateKey()
    }

    /// Re-checks the stored key. Offline or server trouble leaves the status alone.
    func validateKey() async {
        guard keyStore.read() != nil else { keyStatus = .anonymous; return }
        do {
            _ = try await api.tldr()
            keyStatus = .valid
        } catch APIError.invalidKey {
            keyStatus = .invalid
        } catch APIError.notYetAvailable {
            keyStatus = .valid
        } catch {}
    }

    /// Only reports anonymous once the Keychain item is really gone; otherwise requests would still send it.
    func removeKey() {
        do {
            try keyStore.delete()
            guard keyStore.read() == nil else { throw KeyNotPersisted() }
            keyError = nil
            keyStatus = .anonymous
        } catch {
            keyError = Self.keychainMessage("remove", error)
        }
    }

    private static func keychainMessage(_ verb: String, _ error: any Error) -> String {
        let code = (error as? KeychainError).map { " (\($0.status))" } ?? ""
        return "Couldn't \(verb) the key in the Keychain\(code). Try again."
    }

    // MARK: - Sync & storage

    func setICloudSync(_ on: Bool) {
        iCloudSync = on
        UserDefaults.standard.set(on, forKey: AppLinks.iCloudDefaultsKey)
    }

    func clearCache() async { await api.clearCache() }
}
