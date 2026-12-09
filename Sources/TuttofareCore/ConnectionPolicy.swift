import Foundation

public enum ConnectionPolicy {
    /// Cached access is allowed only for transport failure, never for revoked access,
    /// expired credentials, malformed responses or business validation errors.
    public static func permitsCachedWorkspace(after error: Error) -> Bool {
        let ns = error as NSError
        guard ns.domain == NSURLErrorDomain else { return false }
        return [NSURLErrorTimedOut, NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost,
                NSURLErrorNetworkConnectionLost, NSURLErrorDNSLookupFailed,
                NSURLErrorNotConnectedToInternet, NSURLErrorInternationalRoamingOff,
                NSURLErrorDataNotAllowed].contains(ns.code)
    }
}
