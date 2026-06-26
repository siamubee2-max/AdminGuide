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
        request.httpBody = try JSONEncoder().encode(body)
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
