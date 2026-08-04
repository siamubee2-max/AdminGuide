import Foundation

enum BackendAPIClient {
    /// Posts `body` as JSON to `path` and decodes the response.
    ///
    /// `baseURL`, `appKey`, and `session` default to the app's real configuration
    /// but are injectable so the request/response pipeline can be unit-tested with
    /// a stubbed `URLProtocol` and without depending on the bundle's Info.plist.
    static func postJSON<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        baseURL: URL? = APIConfig.backendBaseURL,
        appKey: String? = APIConfig.appAPIKey,
        session: URLSession = .shared
    ) async throws -> Response {
        guard let base = baseURL else {
            throw APIError.notConfigured
        }
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let appKey {
            request.setValue(appKey, forHTTPHeaderField: "X-App-Key")
        }
        // Pass the Supabase user JWT when a session exists so the AI Edge
        // Function can enforce the free-scan quota server-side for this user.
        // Best-effort: without it the server stays in monitor mode.
        if APIConfig.isSupabaseEnabled,
           let token = try? await SupabaseAuth.shared.validAccessToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let bodyData = try JSONEncoder().encode(body)
        request.httpBody = bodyData

        // App Attest: prove this is a genuine app instance on real hardware.
        // No-op on Simulator / unsupported devices, so existing behaviour and
        // unit tests are unaffected; the server decides if it is mandatory.
        let attestHeaders = await AppAttestService.shared.headers(
            for: bodyData, baseURL: base, appKey: appKey, session: session
        )
        for (field, value) in attestHeaders {
            request.setValue(value, forHTTPHeaderField: field)
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200 ..< 300).contains(http.statusCode) else {
            throw APIError.httpStatus(http.statusCode)
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }

    enum APIError: LocalizedError {
        case notConfigured
        case invalidResponse
        case httpStatus(Int)

        var errorDescription: String? {
            switch self {
            case .notConfigured: "Backend non configuré (ADMIN_API_BASE_URL)"
            case .invalidResponse: "Réponse serveur invalide"
            case .httpStatus(let code): "Erreur serveur (\(code))"
            }
        }
    }
}
