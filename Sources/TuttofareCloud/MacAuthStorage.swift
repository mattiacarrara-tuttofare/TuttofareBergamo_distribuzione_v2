#if os(macOS)
import Foundation
import Security
import Supabase

/// A separate namespace avoids reopening items created by earlier ad-hoc builds.
/// The login Keychain controls access using the signed app's designated requirement.
/// Tokens never enter UserDefaults, a file, iCloud, or an in-memory fallback.
final class MacAuthStorage: AuthLocalStorage, @unchecked Sendable {
    static let service = "com.tuttofarebergamosrl.gestione.auth.macos.v2"
    static let sessionKey = "tuttofare-macos-session"
    private let service: String
    private let lock = NSRecursiveLock()
    private var writeFailure: OSStatus?

    init(service: String = MacAuthStorage.service) { self.service = service }

    private func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service, kSecAttrAccount as String: key,
         kSecAttrSynchronizable as String: false]
    }

    func store(key: String, value: Data) throws {
        lock.lock(); defer { lock.unlock() }
        let attributes = [kSecValueData as String: value]
        var status = SecItemUpdate(query(key) as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var item = query(key)
            item[kSecValueData as String] = value
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        writeFailure = status == errSecSuccess ? nil : status
        guard status == errSecSuccess else { throw MacSessionStorageError.unavailable }
    }

    func retrieve(key: String) throws -> Data? {
        lock.lock(); defer { lock.unlock() }
        var item = query(key)
        item[kSecReturnData as String] = true
        item[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(item as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw MacSessionStorageError.unavailable }
        return data
    }

    func remove(key: String) throws {
        lock.lock(); defer { lock.unlock() }
        let status = SecItemDelete(query(key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            writeFailure = status
            throw MacSessionStorageError.unavailable
        }
    }

    /// Check the real Keychain before sending an email; don't promise a saved login if it is locked.
    func prepareSignIn() throws {
        let key = "storage-check-" + UUID().uuidString
        let value = Data(UUID().uuidString.utf8)
        try store(key: key, value: value)
        defer { try? remove(key: key) }
        guard try retrieve(key: key) == value else { throw MacSessionStorageError.unavailable }
    }

    /// The SDK logs storage errors instead of throwing them; verify persistence ourselves.
    func verifySavedSession(_ session: Session) throws {
        lock.lock(); defer { lock.unlock() }
        guard writeFailure == nil,
              let data = try retrieve(key: Self.sessionKey),
              let saved = try? JSONDecoder().decode(Session.self, from: data),
              saved.user.id == session.user.id, !saved.refreshToken.isEmpty,
              saved.expiresAt >= session.expiresAt else { throw MacSessionStorageError.unavailable }
    }

    func verifyReadable() throws { _ = try retrieve(key: Self.sessionKey) }

    func verifySignedOut() throws {
        guard try retrieve(key: Self.sessionKey) == nil else { throw MacSessionStorageError.unavailable }
    }
}

public enum MacSessionStorageError: LocalizedError {
    case unavailable
    public var errorDescription: String? {
        "Il Portachiavi del Mac non è disponibile. Sblocca il portachiavi «login» in Accesso Portachiavi e riprova. L’accesso non viene salvato in modo non protetto; non serve richiedere altri link email finché questo problema non è risolto."
    }
}
#endif
