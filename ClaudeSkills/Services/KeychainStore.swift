import Foundation
import Security

// MARK: - KeychainStore
//
// Tiny wrapper around Security's SecItem APIs for storing short string
// values (auth credentials, opaque tokens). Items are scoped to the app
// via the kSecAttrService key. Stored items survive app reinstalls and
// are encrypted at rest by the OS.

final class KeychainStore {

    static let shared = KeychainStore()

    private let service: String

    private init(service: String = "com.claudeskills.app.account") {
        self.service = service
    }

    // MARK: - Public typed API

    enum Key: String {
        case signedInUserID
    }

    @discardableResult
    func set(_ key: Key, value: String) -> Bool {
        set(key: key.rawValue, value: value)
    }

    func get(_ key: Key) -> String? {
        get(key: key.rawValue)
    }

    @discardableResult
    func delete(_ key: Key) -> Bool {
        delete(key: key.rawValue)
    }

    // MARK: - Generic string API

    @discardableResult
    func set(key: String, value: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }

        let query: [CFString: Any] = [
            kSecClass:        kSecClassGenericPassword,
            kSecAttrService:  service,
            kSecAttrAccount:  key
        ]

        // Upsert: try update first; if not found, add.
        let attrs: [CFString: Any] = [
            kSecValueData:    data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        if updateStatus != errSecItemNotFound { return false }

        var addQuery = query
        addQuery[kSecValueData] = data
        addQuery[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        return addStatus == errSecSuccess
    }

    func get(key: String) -> String? {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: key,
            kSecReturnData:  true,
            kSecMatchLimit:  kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let str = String(data: data, encoding: .utf8)
        else { return nil }
        return str
    }

    @discardableResult
    func delete(key: String) -> Bool {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: key
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
