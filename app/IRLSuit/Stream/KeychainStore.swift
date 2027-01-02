import Foundation
import IRLSuitCore
import Security

/// Guarda la clave del enlace de cada sesión en el llavero del iPhone.
@MainActor
enum KeychainStore {
    private static var temporary: [UUID: String] = [:]

    private static func query(_ id: UUID) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.irlsuit.enlace", kSecAttrAccount: id.uuidString]
    }

    /// La clave de la sesión; la crea la primera vez.
    static func key(for id: UUID) -> String {
        var search = query(id)
        search[kSecReturnData] = true
        var found: CFTypeRef?
        switch SecItemCopyMatching(search as CFDictionary, &found) {
        case errSecSuccess:
            if let data = found as? Data, let key = String(data: data, encoding: .utf8) { return key }
            return renew(for: id)
        case errSecItemNotFound:
            return renew(for: id)
        default:
            // Un fallo pasajero no debe cambiar el enlace que ya está en OBS.
            if let key = temporary[id] { return key }
            let key = SessionLink.randomKey()
            temporary[id] = key
            return key
        }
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
