import Foundation

enum BackendAPIClient {
    static func postJSON<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body
    ) async throws -> Response {
        guard let base = APIConfig.backendBaseURL else {
            throw APIError.notConfigured
        }
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let key = APIConfig.appAPIKey {
            request.setValue(key, forHTTPHeaderField: "X-App-Key")
        }
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: request)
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
