import Foundation
import CryptoKit
import CommonCrypto

public struct BackupAsset:Codable,Sendable {
    public var id:String
    public var bytes:Data
    public var sha256:String
    public init(id:String,bytes:Data){self.id=id;self.bytes=bytes;self.sha256=BackupArchive.hash(bytes)}
}
public struct BackupPayload:Codable,Sendable {
    public var canonical:String
    public var digest:String
    public var files:[BackupAsset]
    public init(canonical:String,digest:String,files:[BackupAsset]){self.canonical=canonical;self.digest=digest;self.files=files}
}
public enum BackupArchive {
    private struct Envelope:Codable {let format:String;let salt:Data;let encrypted:Data}
    public static func hash(_ data:Data)->String{SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()}
    private static func key(password:String,salt:Data)throws->SymmetricKey {
        guard password.utf8.count>=12,password.utf8.count<=1024,salt.count==32 else{throw APIError.validation("Usa una password di almeno 12 caratteri.")}
        let pass=Array(password.utf8);var output=[UInt8](repeating:0,count:32)
        let status=pass.withUnsafeBytes{p in salt.withUnsafeBytes{s in CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),p.baseAddress?.assumingMemoryBound(to:Int8.self),pass.count,s.baseAddress?.assumingMemoryBound(to:UInt8.self),salt.count,CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),600_000,&output,32)}}
        guard status==kCCSuccess else{throw APIError.validation("Protezione del backup non riuscita.")};return SymmetricKey(data:output)
    }
    public static func seal(_ payload:BackupPayload,password:String)throws->Data {
        try validate(payload)
        let salt=SymmetricKey(size:.bits256).withUnsafeBytes{Data($0)}
        let data=try JSONEncoder().encode(payload)
        guard let encrypted=try AES.GCM.seal(data,using:key(password:password,salt:salt),authenticating:Data("tuttofare-backup-v1".utf8)).combined else{throw APIError.validation("Protezione del backup non riuscita.")}
        return try JSONEncoder().encode(Envelope(format:"tuttofare-backup-v1",salt:salt,encrypted:encrypted))
    }
    public static func open(_ data:Data,password:String)throws->BackupPayload {
        guard data.count<=500_000_000 else{throw APIError.validation("Il backup supera il limite supportato.")}
        do {
            let envelope=try JSONDecoder().decode(Envelope.self,from:data)
            guard envelope.format=="tuttofare-backup-v1" else{throw APIError.validation("Formato backup non riconosciuto.")}
            let plain=try AES.GCM.open(AES.GCM.SealedBox(combined:envelope.encrypted),using:key(password:password,salt:envelope.salt),authenticating:Data(envelope.format.utf8))
            let result=try JSONDecoder().decode(BackupPayload.self,from:plain);try validate(result);return result
        }catch{throw APIError.validation("Password errata oppure backup incompleto o modificato.")}
    }
    public static func validate(_ payload:BackupPayload)throws {
        guard hash(Data(payload.canonical.utf8))==payload.digest,let json=try JSONSerialization.jsonObject(with:Data(payload.canonical.utf8)) as? [String:Any],json["format"] as? String=="tuttofare-data-v1",json["project"] as? String=="xrdarqwbhayjfjbshcal",let tables=json["tables"] as? [String:Any],let files=tables["files"] as? [[String:Any]] else{throw APIError.validation("Il contenuto del backup non supera la verifica.")}
        guard Set(payload.files.map(\.id)).count==payload.files.count,payload.files.count==files.count else{throw APIError.validation("Il backup non contiene tutti gli allegati.")}
        for file in files {
            guard let id=file["id"] as? String,UUID(uuidString:id) != nil,let size=file["size"] as? Int,let asset=payload.files.first(where:{$0.id==id}),asset.bytes.count==size,hash(asset.bytes)==asset.sha256 else{throw APIError.validation("Un allegato del backup non è completo.")}
        }
    }
}
