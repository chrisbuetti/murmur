import Foundation
import Security

// Stores optional cloud API keys in the macOS Keychain instead of UserDefaults so
// they are never written to disk in plain text. Only used when the user opts into
// the cloud cleanup mode.

enum KeychainStore {
    private static func account(for provider: String) -> String { "murmur.\(provider).apiKey" }
    private static let service = "com.murmur.apikeys"

    static func setAPIKey(_ key: String, for provider: String) {
        let acct = account(for: provider)
        let data = key.data(using: .utf8) ?? Data()

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: acct
        ]
        SecItemDelete(query as CFDictionary)

        var add = query
        add[kSecValueData as String] = data
        SecItemAdd(add as CFDictionary, nil)
    }

    static func apiKey(for provider: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account(for: provider),
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let str = String(data: data, encoding: .utf8) else {
            return nil
        }
        return str
    }
}
