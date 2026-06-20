import Foundation
import Security
import CryptoKit

final class KeychainService {
    static let shared = KeychainService()
    private init() {}

    private let service = AppConstants.bundleID

    // MARK: - Generic CRUD

    func save(key: String, value: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        return save(key: key, data: data)
    }

    func save(key: String, data: Data) -> Bool {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: key,
            kSecValueData:   data
        ]
        SecItemDelete(query as CFDictionary)
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    func load(key: String) -> String? {
        loadData(key: key).flatMap { String(data: $0, encoding: .utf8) }
    }

    func loadData(key: String) -> Data? {
        let query: [CFString: Any] = [
            kSecClass:            kSecClassGenericPassword,
            kSecAttrService:      service,
            kSecAttrAccount:      key,
            kSecReturnData:       true,
            kSecMatchLimit:       kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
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

    // MARK: - Passcode (SHA-256 hashed)

    func savePasscode(_ passcode: String) -> Bool {
        let hash = SHA256.hash(data: Data(passcode.utf8))
            .compactMap { String(format: "%02x", $0) }.joined()
        return save(key: KeychainKeys.passcode, value: hash)
    }

    func verifyPasscode(_ passcode: String) -> Bool {
        guard let stored = load(key: KeychainKeys.passcode) else { return false }
        let hash = SHA256.hash(data: Data(passcode.utf8))
            .compactMap { String(format: "%02x", $0) }.joined()
        return stored == hash
    }

    func hasPasscode() -> Bool { load(key: KeychainKeys.passcode) != nil }

    func deletePasscode() { delete(key: KeychainKeys.passcode) }

    // MARK: - API Keys (typed accessors)

    var binanceApiKey: String? {
        get { load(key: KeychainKeys.binanceApiKey) }
        set { set(key: KeychainKeys.binanceApiKey, value: newValue) }
    }

    var binanceSecretKey: String? {
        get { load(key: KeychainKeys.binanceSecretKey) }
        set { set(key: KeychainKeys.binanceSecretKey, value: newValue) }
    }

    var bybitApiKey: String? {
        get { load(key: KeychainKeys.bybitApiKey) }
        set { set(key: KeychainKeys.bybitApiKey, value: newValue) }
    }

    var bybitSecretKey: String? {
        get { load(key: KeychainKeys.bybitSecretKey) }
        set { set(key: KeychainKeys.bybitSecretKey, value: newValue) }
    }

    var nansenApiKey: String? {
        get { load(key: KeychainKeys.nansenApiKey) }
        set { set(key: KeychainKeys.nansenApiKey, value: newValue) }
    }

    var zerionApiKey: String? {
        get { load(key: KeychainKeys.zerionApiKey) }
        set { set(key: KeychainKeys.zerionApiKey, value: newValue) }
    }

    var heliusApiKey: String? {
        get { load(key: KeychainKeys.heliusApiKey) }
        set { set(key: KeychainKeys.heliusApiKey, value: newValue) }
    }

    // MARK: - Private Helper

    private func set(key: String, value: String?) {
        if let v = value { _ = save(key: key, value: v) }
        else             { delete(key: key) }
    }
}
