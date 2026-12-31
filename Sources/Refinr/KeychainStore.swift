import Foundation
import Security

/// Stores API keys in the macOS Keychain. Keys are never written anywhere else.
enum KeychainStore {
    private static func query(_ provider: ProviderID) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "app.refinr.Refinr",
            kSecAttrAccount: provider.rawValue,
        ]
    }

    static func key(for provider: ProviderID) -> String? {
        var request = query(provider)
        request[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Checks for a key without reading it.
    static func hasKey(for provider: ProviderID) -> Bool {
        SecItemCopyMatching(query(provider) as CFDictionary, nil) == errSecSuccess
    }

    static func save(_ key: String, for provider: ProviderID) -> Bool {
        delete(for: provider)
        var item = query(provider)
        item[kSecValueData] = Data(key.utf8)
        item[kSecAttrLabel] = "Refinr: \(provider.name) API key"
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func delete(for provider: ProviderID) {
        SecItemDelete(query(provider) as CFDictionary)
    }
}
