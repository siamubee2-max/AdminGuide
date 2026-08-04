import Foundation

struct LinkingService {
    struct GenerateResponse: Decodable {
        let success: Bool
        let code: String?
        /// Epoch milliseconds (the server sends `Date.now() + 24h`).
        let expiresAt: Double?
        /// Human-readable duration, e.g. "24 heures".
        let expiresIn: String?
    }

    struct ValidateResponse: Decodable {
        let success: Bool
        let helperName: String?
        let helperPhone: String?
    }

    static func generateCode(helperName: String, helperPhone: String? = nil) async throws -> String {
        struct Body: Encodable {
            let helperName: String
            let helperPhone: String?
        }
        let envelope: GenerateResponse = try await BackendAPIClient.postJSON(
            path: "api/linking/generate",
            body: Body(helperName: helperName, helperPhone: helperPhone)
        )
        guard envelope.success, let code = envelope.code else {
            throw LinkingError.failed
        }
        return code
    }

    static func validateCode(_ code: String) async throws -> ValidateResponse {
        struct Body: Encodable { let code: String }
        return try await BackendAPIClient.postJSON(path: "api/linking/validate", body: Body(code: code))
    }

    enum LinkingError: Error { case failed }
}
