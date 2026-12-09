import Foundation

/// A per-user credential supplied by a future, separately verified native sign-in flow.
/// Never supply the Sites service/bypass bearer or a database administrative credential.
public protocol NativeCredentials: Sendable {
    func userAccessToken() async throws -> String
}

public enum APIError: LocalizedError {
    case unconfigured, invalidAddress, signInRequired, forbidden, conflict(String), validation(String), unavailable, invalidResponse
    public var errorDescription: String? {
        switch self {
        case .unconfigured: "Il collegamento cloud dell’app non è ancora configurato."
        case .invalidAddress: "L’indirizzo del servizio non è valido."
        case .signInRequired: "Accedi di nuovo prima di continuare."
        case .forbidden: "Il tuo account non è autorizzato a questa operazione."
        case .conflict(let message), .validation(let message): message
        case .unavailable: "Il servizio non è disponibile. Controlla la connessione e riprova."
        case .invalidResponse: "Il servizio ha restituito una risposta inattesa. Il salvataggio va verificato prima di ripeterlo."
        }
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

/// Transport preparation only: the published Sites app does not yet accept native user tokens.
/// The app intentionally does not instantiate this client until a native backend is deployed.
public actor APIClient {
    private let origin: URL
    private let credentials: any NativeCredentials
    private let session: URLSession
    private let redirectGuard = NoRedirects()
    public init(origin: URL, credentials: any NativeCredentials) throws {
        guard origin.scheme == "https", origin.host != nil, origin.user == nil, origin.password == nil,
              origin.query == nil, origin.fragment == nil, origin.path.isEmpty || origin.path == "/" else { throw APIError.invalidAddress }
        self.origin = origin
        self.credentials = credentials
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 120
        session = URLSession(configuration: config, delegate: redirectGuard, delegateQueue: nil)
    }
    public func workspace() async throws -> Workspace {
        let data = try await perform(method: "GET", components: ["workspace"], body: nil)
        do { return try JSONDecoder().decode(Workspace.self, from: data) } catch { throw APIError.invalidResponse }
    }
    /// No automatic mutation retries. Callers retain a stable id for create/upload operations.
    public func mutate<Body: Encodable & Sendable>(method: String, components: [String], body: Body) async throws -> Data {
        guard ["POST", "PATCH", "DELETE"].contains(method) else { throw APIError.invalidAddress }
        return try await perform(method: method, components: components, body: JSONEncoder().encode(body))
    }
    private func perform(method: String, components: [String], body: Data?) async throws -> Data {
        guard !components.isEmpty, components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("/") && !$0.contains("?") && !$0.contains("#") }) else { throw APIError.invalidAddress }
        var url = origin.appendingPathComponent("api")
        for component in components { url.appendPathComponent(component) }
        let token = try await credentials.userAccessToken()
        guard !token.isEmpty, !token.contains("\r"), !token.contains("\n") else { throw APIError.signInRequired }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        if response.statusCode == 401 { throw APIError.signInRequired }
        if response.statusCode == 403 { throw APIError.forbidden }
        struct ErrorBody: Decodable { let error: String }
        if response.statusCode == 409 { throw APIError.conflict((try? JSONDecoder().decode(ErrorBody.self, from: data).error) ?? "Il lavoro è cambiato. Aggiorna la pratica prima di continuare.") }
        if (400..<500).contains(response.statusCode) { throw APIError.validation((try? JSONDecoder().decode(ErrorBody.self, from: data).error) ?? "Controlla i dati della richiesta.") }
        guard (200..<300).contains(response.statusCode) else { throw APIError.unavailable }
        guard data.count <= 20 * 1024 * 1024, response.mimeType == "application/json" else { throw APIError.invalidResponse }
        return data
    }
}
