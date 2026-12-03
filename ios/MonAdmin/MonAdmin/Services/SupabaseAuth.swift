import Foundation
import Security

// MARK: - Token storage
//
// Audit du 27/11/2026 (finding M1) : les jetons de session vivaient dans
// `UserDefaults`, lisible dans une sauvegarde ou sur un appareil jailbreaké.
// Ils sont désormais dans le Keychain, en `AfterFirstUnlockThisDeviceOnly` :
// disponible après le premier déverrouillage (le fond n'a pas besoin de lire
// le jeton avant), non migrable vers un autre appareil, jamais synchronisé
// iCloud.
//
// L'abstraction `TokenStorage` existe pour deux raisons : garder les tests
// hors Keychain (simulateur sans trousseau partagé, injections), et permettre
// la migration depuis UserDefaults sans dupliquer la logique de session.

/// Contrat minimal de stockage utilisé par `SupabaseAuth`.
protocol TokenStorage: Sendable {
    func string(forKey key: String) -> String?
    func double(forKey key: String) -> Double
    func setString(_ value: String?, forKey key: String)
    func setDouble(_ value: Double, forKey key: String)
}

/// Stockage Keychain (`kSecClassGenericPassword`), par service + compte.
final class KeychainTokenStorage: TokenStorage, @unchecked Sendable {
    /// Le service isole les éléments de cette app dans le Keychain partagé.
    private let service: String

    init(service: String = "com.adminguide.monadmin.auth") {
        self.service = service
    }

    private func baseQuery(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }

    func string(forKey key: String) -> String? {
        var query = baseQuery(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func double(forKey key: String) -> Double {
        guard let raw = string(forKey: key) else { return 0 }
        return Double(raw) ?? 0
    }

    func setString(_ value: String?, forKey key: String) {
        guard let value else {
            SecItemDelete(baseQuery(key) as CFDictionary)
            return
        }
        let query = baseQuery(key)
        let attributes: [String: Any] = [
            kSecValueData as String: Data(value.utf8),
            // Non migrable, non synchronisé : un jeton de session ne quitte pas
            // l'appareil qui l'a obtenu.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        if SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess {
            SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        } else {
            var item = query
            attributes.forEach { item[$0] = $1 }
            SecItemAdd(item as CFDictionary, nil)
        }
    }

    func setDouble(_ value: Double, forKey key: String) {
        setString(String(value), forKey: key)
    }
}

/// Adaptateur `UserDefaults` — pour les tests, et comme source de migration des
/// installations existantes. Homonymes de clés conservés exprès.
final class UserDefaultsTokenStorage: TokenStorage, @unchecked Sendable {
    private let defaults: UserDefaults

    init(_ defaults: UserDefaults) {
        self.defaults = defaults
    }

    func string(forKey key: String) -> String? { defaults.string(forKey: key) }
    func double(forKey key: String) -> Double { defaults.double(forKey: key) }

    func setString(_ value: String?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    func setDouble(_ value: Double, forKey key: String) {
        defaults.set(value, forKey: key)
    }
}

/// Migration des jetons historiquement stockés en `UserDefaults` vers le
/// stockage fourni, puis effacement des copies en clair. Idempotent : ne fait
/// rien si le Keychain a déjà une session.
enum TokenMigration {
    static let accessKey = "l99.sb_access_token"
    static let refreshKey = "l99.sb_refresh_token"
    static let expiryKey = "l99.sb_expires_at"

    static func migrateIfNeeded(from defaults: UserDefaults, into store: TokenStorage) {
        guard store.string(forKey: accessKey) == nil else { return }
        guard let legacyAccess = defaults.string(forKey: accessKey) else { return }

        store.setString(legacyAccess, forKey: accessKey)
        if let refresh = defaults.string(forKey: refreshKey) {
            store.setString(refresh, forKey: refreshKey)
        }
        let expiry = defaults.double(forKey: expiryKey)
        if expiry > 0 {
            store.setDouble(expiry, forKey: expiryKey)
        }
        for key in [accessKey, refreshKey, expiryKey] {
            defaults.removeObject(forKey: key)
        }
    }
}

// MARK: - Session

/// Manages a Supabase anonymous-auth session — one anonymous user per install.
///
/// RLS requires every PostgREST request to carry a real user JWT (the public
/// anon key alone has no access). This actor signs the device in anonymously
/// on first use, persists the tokens, and refreshes them before they expire so
/// `SupabaseRESTClient` always has a valid `Authorization: Bearer <jwt>`.
///
/// Tokens are persisted through `TokenStorage`; the app uses the Keychain
/// (`shared`), while tests inject an in-memory or `UserDefaults` store.
actor SupabaseAuth {
    static let shared: SupabaseAuth = {
        let store = KeychainTokenStorage()
        // Installations existantes : jetons encore en UserDefaults.
        TokenMigration.migrateIfNeeded(from: .standard, into: store)
        return SupabaseAuth(tokenStore: store)
    }()

    private let accessKey = SupabaseAuth.accessTokenKey
    private let refreshKey = "l99.sb_refresh_token"
    private let expiryKey = "l99.sb_expires_at"

    /// Clé du jeton d'accès, partagée avec `TokenMigration` et
    /// `persistedUserID(from:)`.
    nonisolated static let accessTokenKey = "l99.sb_access_token"

    /// `sub` du JWT Supabase, décodé localement et SANS vérifier la signature :
    /// le serveur reste seul juge (RLS + `consume_scan`). Sert uniquement à
    /// donner à RevenueCat le même identifiant que `auth.uid()`, pour que le
    /// webhook puisse écrire `premium_entitlements` sur la bonne ligne.
    nonisolated static func userID(fromJWT token: String) -> String? {
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var payload = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sub = object["sub"] as? String,
              !sub.isEmpty
        else { return nil }
        return sub
    }

    /// Identité déjà persistée, sans aucun appel réseau — utilisable depuis
    /// `Purchases.configure`, qui est synchrone.
    nonisolated static func persistedUserID(
        from store: any TokenStorage = KeychainTokenStorage()
    ) -> String? {
        guard let token = store.string(forKey: accessTokenKey) else { return nil }
        return userID(fromJWT: token)
    }

    /// Identité courante, en créant/rafraîchissant la session anonyme au besoin.
    func currentUserID() async -> String? {
        guard let token = try? await validAccessToken() else { return nil }
        return Self.userID(fromJWT: token)
    }

    private var accessToken: String?
    private var refreshToken: String?
    private var expiresAt: TimeInterval
    private var inFlight: Task<String, Error>?

    private let store: any TokenStorage
    private let session: URLSession
    private let baseURLProvider: @Sendable () -> URL?
    private let anonKeyProvider: @Sendable () -> String?

    /// Dependencies default to the app's real configuration but are injectable so
    /// the token lifecycle can be unit-tested with a stubbed `URLProtocol` session
    /// and an isolated `TokenStorage`, without touching the keychain or the network.
    init(
        tokenStore: any TokenStorage = KeychainTokenStorage(),
        session: URLSession = .shared,
        baseURL: @escaping @Sendable @autoclosure () -> URL? = APIConfig.supabaseURL,
        anonKey: @escaping @Sendable @autoclosure () -> String? = APIConfig.supabaseAnonKey
    ) {
        self.store = tokenStore
        self.session = session
        self.baseURLProvider = baseURL
        self.anonKeyProvider = anonKey
        accessToken = tokenStore.string(forKey: accessKey)
        refreshToken = tokenStore.string(forKey: refreshKey)
        expiresAt = tokenStore.double(forKey: expiryKey)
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

        store.setString(accessToken, forKey: accessKey)
        store.setString(refreshToken, forKey: refreshKey)
        store.setDouble(expiresAt, forKey: expiryKey)
        return session.access_token
    }

    private struct AuthSession: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_at: TimeInterval?
        let expires_in: TimeInterval?
    }
}
