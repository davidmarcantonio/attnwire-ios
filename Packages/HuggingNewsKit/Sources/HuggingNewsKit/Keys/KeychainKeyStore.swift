import Foundation
import Security

public struct KeychainError: Error, Equatable { public let status: OSStatus }

/// Stores the HuggingNews API key in the Keychain; synchronizable items sync via iCloud Keychain.
public struct KeychainKeyStore: KeyStore {
    public static let defaultService = "com.davidmarcantonio.attnwire.apikey"

    private let service: String
    private let account = "default"
    private let synchronizable: Bool

    public init(service: String = KeychainKeyStore.defaultService, synchronizable: Bool = true) {
        self.service = service
        self.synchronizable = synchronizable
    }

    private var baseQuery: [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if synchronizable {
            // iCloud Keychain lives in the data-protection keychain (needs a signed app with
            // keychain entitlements). Match both synced and device-only copies.
            query[kSecUseDataProtectionKeychain as String] = true
            query[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        }
        return query
    }

    public func read() -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func save(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return try delete() }
        let data = Data(trimmed.utf8)

        let status = SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw KeychainError(status: status) }

        var add = baseQuery
        if synchronizable { add[kSecAttrSynchronizable as String] = kCFBooleanTrue }
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        add[kSecValueData as String] = data
        let addStatus = SecItemAdd(add as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw KeychainError(status: addStatus) }
    }

    public func delete() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
    }
}
