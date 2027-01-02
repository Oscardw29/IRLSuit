import Foundation
import IRLSuitCore
import Security

/// Guarda la clave del enlace de cada sesión en el llavero del iPhone.
enum KeychainStore {
    private static func query(_ id: UUID) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.irlsuit.enlace", kSecAttrAccount: id.uuidString]
    }

    /// La clave de la sesión; la crea la primera vez.
    static func key(for id: UUID) -> String {
        var search = query(id)
        search[kSecReturnData] = true
        var found: CFTypeRef?
        if SecItemCopyMatching(search as CFDictionary, &found) == errSecSuccess,
           let data = found as? Data, let key = String(data: data, encoding: .utf8) { return key }
        return renew(for: id)
    }

    /// Cambia la clave: los enlaces anteriores dejan de servir.
    @discardableResult
    static func renew(for id: UUID) -> String {
        delete(for: id)
        let key = SessionLink.randomKey()
        var item = query(id)
        item[kSecValueData] = Data(key.utf8)
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
        return key
    }

    static func delete(for id: UUID) { SecItemDelete(query(id) as CFDictionary) }
}
