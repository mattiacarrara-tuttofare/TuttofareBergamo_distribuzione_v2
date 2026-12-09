import Foundation
import Security
import XCTest
import TuttofareCore
@testable import OfflineVaultTestSupport

private struct OfflineVaultFixture {
    let directory:URL
    let service:String
    let user=UUID().uuidString

    var file:URL { directory.appendingPathComponent(user+".sealed") }
    var query:[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:service,
         kSecAttrAccount as String:"device",
         kSecAttrSynchronizable as String:false]
    }
    func keyData() throws -> Data? {
        var result:CFTypeRef?
        let status=SecItemCopyMatching(query.merging([
            kSecReturnData as String:true,
            kSecMatchLimit as String:kSecMatchLimitOne
        ]){_,new in new} as CFDictionary,&result)
        if status==errSecItemNotFound { return nil }
        guard status==errSecSuccess,let data=result as? Data else { throw FixtureFailure.keychain(status) }
        return data
    }
    func deleteTestKey() throws {
        precondition(service.hasPrefix("com.tuttofarebergamosrl.tests.offline."))
        let status=SecItemDelete(query as CFDictionary)
        guard status==errSecSuccess || status==errSecItemNotFound else { throw FixtureFailure.keychain(status) }
    }
    func replaceTestKey(with data:Data) throws {
        precondition(service.hasPrefix("com.tuttofarebergamosrl.tests.offline."))
        let status=SecItemUpdate(query as CFDictionary,[kSecValueData as String:data] as CFDictionary)
        guard status==errSecSuccess else { throw FixtureFailure.keychain(status) }
    }
    func archive(withPending:Bool=false) -> OfflineArchive {
        let pending:PendingOperation=PendingOperation(
            id:UUID().uuidString,user:user,title:"Allegato inventato",kind:"attachment",
            fields:["mime":"application/pdf"],context:AttachmentContext(practice:UUID().uuidString),
            bytes:Data("Allegato sintetico per collaudo".utf8),created:Date(timeIntervalSince1970:1_700_000_000),problem:nil)
        return OfflineArchive(user:user,workspace:nil,saved:Date(timeIntervalSince1970:1_700_000_000),pending:withPending ? [pending]:[])
    }
}

private enum FixtureFailure:Error { case keychain(OSStatus) }

@MainActor private func withVault(_ body:(OfflineVaultFixture,OfflineVault)throws->Void)throws {
    let identifier=UUID().uuidString
    let fixture=OfflineVaultFixture(
        directory:FileManager.default.temporaryDirectory.appendingPathComponent("TuttofareOfflineTests-"+identifier,isDirectory:true),
        service:"com.tuttofarebergamosrl.tests.offline."+identifier)
    defer {
        try? fixture.deleteTestKey()
        try? FileManager.default.removeItem(at:fixture.directory)
    }
    let vault=OfflineVault(service:fixture.service,directory:fixture.directory)
    try body(fixture,vault)
}

@MainActor private func expectVaultError<T>(_ expected:OfflineVaultError,_ expression:@autoclosure ()throws->T,file:StaticString=#filePath,line:UInt=#line) {
    XCTAssertThrowsError(try expression(),file:file,line:line) { error in
        XCTAssertEqual(error as? OfflineVaultError,Optional(expected),file:file,line:line)
    }
}

final class OfflineVaultRegressionTests:XCTestCase {
    func testRoundTripUsesSameKeyAndPreservesPendingAttachment() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                XCTAssertTrue(try vault.load(fixture.user).pending.isEmpty)
                XCTAssertNil(try fixture.keyData())
                let original=fixture.archive(withPending:true)
                try vault.save(original)
                let key=try XCTUnwrap(try fixture.keyData())
                XCTAssertEqual(key.count,32)
                var reopened=try vault.load(fixture.user)
                XCTAssertEqual(reopened.user,original.user)
                XCTAssertEqual(reopened.pending.count,1)
                XCTAssertEqual(reopened.pending.first?.id,original.pending.first?.id)
                XCTAssertEqual(reopened.pending.first?.bytes,original.pending.first?.bytes)
                reopened.saved=Date(timeIntervalSince1970:1_700_000_100)
                try vault.save(reopened)
                XCTAssertEqual(try fixture.keyData(),key)
                XCTAssertEqual(try vault.load(fixture.user).pending.first?.bytes,original.pending.first?.bytes)
            }
        }
    }

    func testMissingKeyNeverCreatesReplacementOrChangesExistingFile() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                let original=fixture.archive(withPending:true)
                try vault.save(original)
                let ciphertext=try Data(contentsOf:fixture.file)
                try fixture.deleteTestKey()
                expectVaultError(.existingKeyUnavailable,try vault.load(fixture.user))
                expectVaultError(.existingKeyUnavailable,try vault.save(fixture.archive()))
                expectVaultError(.existingKeyUnavailable,try vault.validateRemoval(fixture.user))
                expectVaultError(.existingKeyUnavailable,try vault.remove(fixture.user))
                XCTAssertNil(try fixture.keyData())
                XCTAssertEqual(try Data(contentsOf:fixture.file),ciphertext)
            }
        }
    }

    func testAnotherUsersArchiveAlsoPreventsReplacementKey() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                try vault.save(fixture.archive())
                let ciphertext=try Data(contentsOf:fixture.file)
                try fixture.deleteTestKey()
                let otherUser=UUID().uuidString
                let other=OfflineArchive(user:otherUser,workspace:nil,saved:Date(),pending:[])
                expectVaultError(.existingKeyUnavailable,try vault.save(other))
                XCTAssertNil(try fixture.keyData())
                XCTAssertEqual(try Data(contentsOf:fixture.file),ciphertext)
                XCTAssertFalse(FileManager.default.fileExists(atPath:fixture.directory.appendingPathComponent(otherUser+".sealed").path))
            }
        }
    }

    func testWrongKeyCannotOverwriteOrRemoveExistingArchive() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                try vault.save(fixture.archive(withPending:true))
                let ciphertext=try Data(contentsOf:fixture.file)
                var wrongKey=try XCTUnwrap(try fixture.keyData())
                wrongKey[wrongKey.startIndex] ^= 0x80
                try fixture.replaceTestKey(with:wrongKey)
                expectVaultError(.archiveNotVerified,try vault.load(fixture.user))
                expectVaultError(.archiveNotVerified,try vault.save(fixture.archive()))
                expectVaultError(.archiveNotVerified,try vault.remove(fixture.user))
                XCTAssertEqual(try fixture.keyData(),wrongKey)
                XCTAssertEqual(try Data(contentsOf:fixture.file),ciphertext)
            }
        }
    }

    func testCorruptArchiveIsPreservedAfterReadWriteAndRemovalFailures() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                try vault.save(fixture.archive(withPending:true))
                let key=try XCTUnwrap(try fixture.keyData())
                var corrupt=try Data(contentsOf:fixture.file)
                corrupt[corrupt.index(before:corrupt.endIndex)] ^= 0x40
                try corrupt.write(to:fixture.file,options:.atomic)
                expectVaultError(.archiveNotVerified,try vault.load(fixture.user))
                expectVaultError(.archiveNotVerified,try vault.save(fixture.archive()))
                expectVaultError(.archiveNotVerified,try vault.remove(fixture.user))
                XCTAssertEqual(try fixture.keyData(),key)
                XCTAssertEqual(try Data(contentsOf:fixture.file),corrupt)
            }
        }
    }

    func testPendingQueueBlocksRemovalEvenWithoutPublishedUIState() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                try vault.save(fixture.archive(withPending:true))
                let ciphertext=try Data(contentsOf:fixture.file)
                let reopened=OfflineVault(service:fixture.service,directory:fixture.directory)
                expectVaultError(.pendingOperations,try reopened.validateRemoval(fixture.user))
                expectVaultError(.pendingOperations,try reopened.remove(fixture.user))
                XCTAssertEqual(try Data(contentsOf:fixture.file),ciphertext)
                XCTAssertEqual(try reopened.load(fixture.user).pending.count,1)
            }
        }
    }

    func testVerifiedEmptyArchiveCanBeRemovedWithoutDeletingKey() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                try vault.save(fixture.archive())
                let key=try XCTUnwrap(try fixture.keyData())
                try vault.validateRemoval(fixture.user)
                try vault.remove(fixture.user)
                XCTAssertFalse(FileManager.default.fileExists(atPath:fixture.file.path))
                XCTAssertEqual(try fixture.keyData(),key)
                XCTAssertTrue(try vault.load(fixture.user).pending.isEmpty)
            }
        }
    }

    func testNonRegularArchiveIsNotTreatedAsMissing() async throws {
        try await MainActor.run {
            try withVault { fixture,vault in
                try FileManager.default.createDirectory(at:fixture.file,withIntermediateDirectories:true)
                expectVaultError(.archiveUnreadable,try vault.load(fixture.user))
                expectVaultError(.existingKeyUnavailable,try vault.save(fixture.archive()))
                expectVaultError(.archiveUnreadable,try vault.remove(fixture.user))
                XCTAssertNil(try fixture.keyData())
                let attributes=try FileManager.default.attributesOfItem(atPath:fixture.file.path)
                XCTAssertEqual(attributes[.type] as? FileAttributeType,.typeDirectory)
            }
        }
    }
}
