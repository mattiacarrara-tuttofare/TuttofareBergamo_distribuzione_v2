import XCTest
@testable import TuttofareCore

final class BackupTests:XCTestCase {
    private func payload()throws->BackupPayload {
        let id=UUID().uuidString,data=Data("PDF inventato".utf8)
        let raw:[String:Any]=["format":"tuttofare-data-v1","project":"xrdarqwbhayjfjbshcal","schema":12,"tables":["files":[["id":id,"size":data.count]]]]
        let canonical=String(data:try JSONSerialization.data(withJSONObject:raw,options:.sortedKeys),encoding:.utf8)!
        return BackupPayload(canonical:canonical,digest:BackupArchive.hash(Data(canonical.utf8)),files:[BackupAsset(id:id,bytes:data)])
    }
    func testEncryptedBackupRoundTripAndWrongPassword()throws {
        let p=try payload(),password="Solo-collaudo-nessun-accesso"
        let data=try BackupArchive.seal(p,password:password)
        XCTAssertFalse(String(data:data,encoding:.utf8)!.contains("PDF inventato"))
        let reopened=try BackupArchive.open(data,password:password)
        XCTAssertEqual(reopened.canonical,p.canonical);XCTAssertEqual(reopened.files[0].bytes,p.files[0].bytes)
        XCTAssertThrowsError(try BackupArchive.open(data,password:"Password-di-prova-sbagliata"))
        XCTAssertThrowsError(try BackupArchive.open(data.dropLast(),password:password))
    }
    func testMissingModifiedOrUnexpectedAssetsCannotPassVerification()throws {
        var p=try payload();p.files=[];XCTAssertThrowsError(try BackupArchive.validate(p))
        p=try payload();p.files[0].bytes=Data("Diverso".utf8);XCTAssertThrowsError(try BackupArchive.validate(p))
        p=try payload();p.canonical+="alterato";XCTAssertThrowsError(try BackupArchive.validate(p))
        XCTAssertThrowsError(try BackupArchive.seal(payload(),password:"breve"))
    }
}
