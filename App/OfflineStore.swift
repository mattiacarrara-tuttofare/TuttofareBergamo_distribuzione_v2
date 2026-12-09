import Foundation
import CryptoKit
import Security
import TuttofareCore

struct PendingOperation:Codable,Identifiable {
    var id:String
    var user:String
    var title:String
    var kind:String
    var fields:[String:String]
    var context:AttachmentContext?
    var bytes:Data?
    var created:Date
    var problem:String?
}
struct OfflineArchive:Codable {
    var user:String
    var workspace:Workspace?
    var saved:Date
    var pending:[PendingOperation]
}

enum OfflineVaultError: LocalizedError, Equatable {
    case existingKeyUnavailable
    case keychainUnavailable
    case archiveUnreadable
    case archiveNotVerified
    case pendingOperations
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .existingKeyUnavailable:
            return "Questa installazione non può aprire la chiave della copia locale. La copia è conservata. Usa l’app originale per completare gli invii oppure richiedi assistenza prima di sostituirla."
        case .keychainUnavailable:
            return "Il Portachiavi non è disponibile. Sblocca il dispositivo e riprova: la chiave dei dati locali non viene sostituita."
        case .archiveUnreadable:
            return "Non riesco a leggere la copia locale. Sblocca il dispositivo e riprova; se il problema continua, richiedi assistenza per recuperarla."
        case .archiveNotVerified:
            return "La copia locale non può essere verificata con questa installazione. Il file è stato conservato. Riprova dall’app originale o richiedi assistenza per recuperarlo."
        case .pendingOperations:
            return "Ci sono invii locali da completare. Apri Altro → Connessione e invii e sincronizzali prima di uscire dall’account."
        case .saveFailed:
            return "Non è stato possibile salvare la copia protetta. Controlla lo spazio disponibile e riprova."
        }
    }
}

/// Device-only key; encrypted snapshots and pending uploads are never stored in UserDefaults.
@MainActor final class OfflineVault {
    private let service:String
    private let directory:URL?

    init(service:String="com.tuttofarebergamosrl.gestione.offline.v1",directory:URL?=nil) {
        self.service=service
        self.directory=directory
    }
    private var keyQuery: [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:"device",kSecAttrSynchronizable as String:false]
    }
    private func existingKey() throws -> SymmetricKey? {
        var found:CFTypeRef?
        let status=SecItemCopyMatching(keyQuery.merging([kSecReturnData as String:true,kSecMatchLimit as String:kSecMatchLimitOne]){_,n in n} as CFDictionary,&found)
        if status==errSecItemNotFound { return nil }
        guard status==errSecSuccess,let data=found as? Data,data.count==32 else {
            throw OfflineVaultError.keychainUnavailable
        }
        return SymmetricKey(data:data)
    }
    private func keyForWriting() throws -> SymmetricKey {
        if let key=try existingKey() { return key }
        // A missing signing/keychain identity must not create a replacement key
        // while any user's encrypted archive is still present.
        let archives:[URL]
        do { archives=try FileManager.default.contentsOfDirectory(at:folder(),includingPropertiesForKeys:nil) }
        catch { throw OfflineVaultError.archiveUnreadable }
        guard !archives.contains(where:{$0.pathExtension.lowercased()=="sealed"}) else {
            throw OfflineVaultError.existingKeyUnavailable
        }
        let key=SymmetricKey(size:.bits256);let data=key.withUnsafeBytes{Data($0)}
        let add=keyQuery.merging([kSecValueData as String:data,kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]){_,n in n}
        let status=SecItemAdd(add as CFDictionary,nil)
        if status==errSecDuplicateItem,let existing=try existingKey() { return existing }
        guard status==errSecSuccess else { throw OfflineVaultError.keychainUnavailable }
        return key
    }
    private func folder() throws -> URL {
        do {
            let folder:URL
            if let directory { folder=directory }
            else { folder=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true).appendingPathComponent("TuttofareProtected",isDirectory:true) }
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            var values=URLResourceValues();values.isExcludedFromBackup=true;var writable=folder;try writable.setResourceValues(values)
            return folder
        } catch { throw OfflineVaultError.archiveUnreadable }
    }
    private func url(_ user:String)throws->URL {
        guard UUID(uuidString:user) != nil else{throw APIError.forbidden}
        return try folder().appendingPathComponent(user+".sealed")
    }
    private func archiveExists(at path:URL)throws->Bool {
        do {
            let attributes=try FileManager.default.attributesOfItem(atPath:path.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular else {
                throw OfflineVaultError.archiveUnreadable
            }
            return true
        } catch {
            let failure=error as NSError
            if failure.domain==NSCocoaErrorDomain && [NSFileNoSuchFileError,NSFileReadNoSuchFileError].contains(failure.code) { return false }
            throw OfflineVaultError.archiveUnreadable
        }
    }
    private func readArchive(_ user:String,from path:URL,using key:SymmetricKey)throws->OfflineArchive {
        let data:Data
        do { data=try Data(contentsOf:path) }
        catch { throw OfflineVaultError.archiveUnreadable }
        do {
            let plain=try AES.GCM.open(AES.GCM.SealedBox(combined:data),using:key,authenticating:Data(user.utf8))
            let archive=try JSONDecoder().decode(OfflineArchive.self,from:plain)
            guard archive.user==user else { throw OfflineVaultError.archiveNotVerified }
            return archive
        } catch { throw OfflineVaultError.archiveNotVerified }
    }
    func load(_ user:String)throws->OfflineArchive {
        let path=try url(user)
        guard try archiveExists(at:path) else{return OfflineArchive(user:user,workspace:nil,saved:Date(),pending:[])}
        guard let key=try existingKey() else { throw OfflineVaultError.existingKeyUnavailable }
        return try readArchive(user,from:path,using:key)
    }
    func save(_ archive:OfflineArchive)throws {
        let data=try JSONEncoder().encode(archive)
        guard data.count<=300_000_000 else{throw APIError.validation("La coda locale è piena. Sincronizza gli allegati prima di aggiungerne altri.")}
        let path=try url(archive.user)
        let key=try keyForWriting()
        // Never replace an existing file unless its key, authentication tag,
        // payload and user identity all pass verification first.
        if try archiveExists(at:path) {
            _ = try readArchive(archive.user,from:path,using:key)
        }
        guard let sealed=try AES.GCM.seal(data,using:key,authenticating:Data(archive.user.utf8)).combined else{throw OfflineVaultError.saveFailed}
        do {
            #if os(iOS)
            try sealed.write(to:path,options:[.atomic,.completeFileProtection])
            #else
            try sealed.write(to:path,options:.atomic)
            try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:path.path)
            #endif
        } catch { throw OfflineVaultError.saveFailed }
    }
    func validateRemoval(_ user:String)throws {
        // The published queue may be empty after a failed restore. Check the
        // actual encrypted archive before allowing account sign-out cleanup.
        guard try load(user).pending.isEmpty else { throw OfflineVaultError.pendingOperations }
    }
    func remove(_ user:String)throws {
        try validateRemoval(user)
        let path=try url(user)
        if try archiveExists(at:path) { try FileManager.default.removeItem(at:path) }
    }
}
