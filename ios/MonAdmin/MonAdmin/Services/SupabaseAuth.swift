import Foundation

/// Manages a Supabase anonymous-auth session — one anonymous user per install.
///
/// RLS requires every PostgREST request to carry a real user JWT (the public
/// anon key alone has no access). This actor signs the device in anonymously
/// on first use, persists the tokens, and refreshes them before they expire so
/// `SupabaseRESTClient` always has a valid `Authorization: Bearer <jwt>`.
///
/// Tokens live in UserDefaults to match the app's existing storage (see
/// `DeviceIdentity`). Moving them to the Keychain is a reasonable hardening
/// follow-up.
actor SupabaseAuth {
    static let shared = SupabaseAuth()

    private let accessKey = "l99.sb_access_token"
    private let refreshKey = "l99.sb_refresh_token"
    private let expiryKey = "l99.sb_expires_at"

    private var accessToken: String?
    private var refreshToken: String?
    private var expiresAt: TimeInterval
    private var inFlight: Task<String, Error>?

    private let store: UserDefaults
    private let session: URLSession
    private let baseURLProvider: @Sendable () -> URL?
    private let anonKeyProvider: @Sendable () -> String?

    /// Dependencies default to the app's real configuration but are injectable so
    /// the token lifecycle can be unit-tested with a stubbed `URLProtocol` session
    /// and an isolated `UserDefaults`, without touching the bundle or the network.
    init(
        store: UserDefaults = .standard,
        session: URLSession = .shared,
        baseURL: @escaping @Sendable @autoclosure () -> URL? = APIConfig.supabaseURL,
        anonKey: @escaping @Sendable @autoclosure () -> String? = APIConfig.supabaseAnonKey
    ) {
        self.store = store
        self.session = session
        self.baseURLProvider = baseURL
        self.anonKeyProvider = anonKey
        accessToken = store.string(forKey: accessKey)
        refreshToken = store.string(forKey: refreshKey)
        expiresAt = store.double(forKey: expiryKey)
    }

    /// A valid access token, refreshing or signing up anonymously as needed.
    func validAccessToken() async throws -> String {
        if let token = accessToken, Date().timeIntervalSince1970 < expiresAt - 60 {
            return token
        }
        return try await renew(forced: false)
    }

    /// Drop the current token and obtain a fresh one (used to retry after 401).
    func forceRefresh() async throws -> String {
        accessToken = nil
        expiresAt = 0
        return try await renew(forced: true)
    }

    /// Forget the current anonymous session so the next request mints a brand-new
    /// anonymous user. Used after a full data deletion (App Store Guideline 5.1.1)
    /// to sever any link to the erased account.
    func resetSession() {
        accessToken = nil
        refreshToken = nil
        expiresAt = 0
        inFlight = nil
        store.removeObject(forKey: accessKey)
        store.removeObject(forKey: refreshKey)
        store.removeObject(forKey: expiryKey)
    }

    // MARK: - Internal

    private func renew(forced: Bool) async throws -> String {
        if let task = inFlight { return try await task.value }

        let task = Task<String, Error> { [refreshToken] in
            if let refresh = refreshToken {
                if let token = try? await self.refreshSession(refresh) { return token }
                // Refresh token invalid/expired → start a fresh anonymous session.
            }
            return try await self.signUpAnonymously()
        }
        inFlight = task
        defer { inFlight = nil }
        return try await task.value
    }

    private func signUpAnonymously() async throws -> String {
        try await persistSession(authRequest(path: "signup", body: Data("{}".utf8)))
    }

    private func refreshSession(_ refresh: String) async throws -> String {
        let body = try JSONSerialization.data(withJSONObject: ["refresh_token": refresh])
        return try await persistSession(authRequest(path: "token?grant_type=refresh_token", body: body))
    }

    private func authRequest(path: String, body: Data) async throws -> AuthSession {
        guard let base = baseURLProvider(), let anon = anonKeyProvider() else {
            throw SupabaseRESTClient.SupabaseError.notConfigured
        }
        guard let url = URL(string: base.appendingPathComponent("auth/v1").absoluteString + "/" + path) else {
            throw SupabaseRESTClient.SupabaseError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(anon, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw SupabaseRESTClient.SupabaseError.httpStatus((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try JSONDecoder().decode(AuthSession.self, from: data)
    }

    @discardableResult
    private func persistSession(_ session: AuthSession) -> String {
        accessToken = session.access_token
        refreshToken = session.refresh_token
        expiresAt = session.expires_at ?? (Date().timeIntervalSince1970 + (session.expires_in ?? 3600))

        store.set(accessToken, forKey: accessKey)
        store.set(refreshToken, forKey: refreshKey)
        store.set(expiresAt, forKey: expiryKey)
        return session.access_token
    }

    private struct AuthSession: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_at: TimeInterval?
        let expires_in: TimeInterval?
    }
}
