#if os(macOS)
import XCTest
import Supabase
@testable import TuttofareCloud

final class MacAuthStorageTests: XCTestCase {
    private func session(expired: Bool = false, user: UUID = UUID()) -> Session {
        Session(accessToken: "synthetic-access", tokenType: "bearer", expiresIn: 3600,
                expiresAt: Date().timeIntervalSince1970 + (expired ? -300 : 3600),
                refreshToken: "synthetic-refresh-" + UUID().uuidString,
                user: User(id: user, appMetadata: [:], userMetadata: [:], aud: "authenticated",
                           createdAt: Date(), updatedAt: Date()))
    }
    private func storage() -> MacAuthStorage {
        MacAuthStorage(service: "com.tuttofarebergamosrl.tests.auth." + UUID().uuidString)
    }

    func testKeychainPersistsAcrossStorageInstancesAndKeepsNamespacesSeparate() throws {
        let service = "com.tuttofarebergamosrl.tests.auth." + UUID().uuidString
        let original = MacAuthStorage(service: service), reopened = MacAuthStorage(service: service)
        let other = storage(), sample = session()
        defer { try? original.remove(key: MacAuthStorage.sessionKey) }
        try original.prepareSignIn()
        try original.store(key: MacAuthStorage.sessionKey, value: JSONEncoder().encode(sample))
        try reopened.verifySavedSession(sample)
        XCTAssertNil(try other.retrieve(key: MacAuthStorage.sessionKey))
        try reopened.remove(key: MacAuthStorage.sessionKey)
        try original.verifySignedOut()
        try original.remove(key: MacAuthStorage.sessionKey) // A repeated logout is harmless.
    }

    func testExpiredSessionRefreshesAndRotatedTokenIsPersistedForNextLaunch() async throws {
        let store = storage(), old = session(expired: true)
        let refreshed = session(user: old.user.id)
        defer { try? store.remove(key: MacAuthStorage.sessionKey) }
        try store.store(key: MacAuthStorage.sessionKey, value: JSONEncoder().encode(old))
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601; encoder.keyEncodingStrategy = .convertToSnakeCase
        let payload = try encoder.encode(refreshed)
        let client = AuthClient(configuration: .init(url: URL(string:"https://auth.invalid/auth/v1")!,
            storageKey: MacAuthStorage.sessionKey, localStorage: store, fetch: { request in
                XCTAssertEqual(request.url?.path, "/auth/v1/token")
                XCTAssertTrue(request.url?.query?.contains("grant_type=refresh_token") == true)
                return (payload, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type":"application/json"])!)
            }, autoRefreshToken: false, emitLocalSessionAsInitialSession: true))
        let resumed = try await client.session
        XCTAssertEqual(resumed.refreshToken, refreshed.refreshToken)
        try store.verifySavedSession(resumed)
        let reopened = AuthClient(configuration: .init(url: URL(string:"https://auth.invalid/auth/v1")!,
            storageKey: MacAuthStorage.sessionKey, localStorage: store, fetch: { _ in
                XCTFail("A valid saved session must not request another login or refresh")
                throw URLError(.notConnectedToInternet)
            }, autoRefreshToken: false, emitLocalSessionAsInitialSession: true))
        let next = try await reopened.session
        XCTAssertEqual(next.user.id, old.user.id)
        XCTAssertEqual(next.refreshToken, refreshed.refreshToken)
    }

    func testNetworkOutagePreservesSavedSessionAndLogoutRemovesIt() async throws {
        let store = storage(), old = session(expired: true)
        defer { try? store.remove(key: MacAuthStorage.sessionKey) }
        try store.store(key: MacAuthStorage.sessionKey, value: JSONEncoder().encode(old))
        let offline = AuthClient(configuration: .init(url: URL(string:"https://auth.invalid/auth/v1")!,
            storageKey: MacAuthStorage.sessionKey, localStorage: store,
            fetch: { _ in throw URLError(.notConnectedToInternet) }, autoRefreshToken: false, emitLocalSessionAsInitialSession: true))
        do { _ = try await offline.session; XCTFail("Expected a connection error") } catch {}
        try store.verifySavedSession(old)
        let online = AuthClient(configuration: .init(url: URL(string:"https://auth.invalid/auth/v1")!,
            storageKey: MacAuthStorage.sessionKey, localStorage: store, fetch: { request in
                return (Data(), HTTPURLResponse(url: request.url!, statusCode: 204, httpVersion: nil, headerFields: nil)!)
            }, autoRefreshToken: false, emitLocalSessionAsInitialSession: true))
        try await online.signOut(scope: .local)
        try store.verifySignedOut()
    }

    func testPersistenceValidationRejectsMissingOrDifferentAccount() throws {
        let store = storage(), first = session(), second = session()
        defer { try? store.remove(key: MacAuthStorage.sessionKey) }
        XCTAssertThrowsError(try store.verifySavedSession(first))
        try store.store(key: MacAuthStorage.sessionKey, value: JSONEncoder().encode(first))
        XCTAssertThrowsError(try store.verifySavedSession(second))
    }
}
#endif
