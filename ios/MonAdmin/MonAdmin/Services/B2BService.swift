import Foundation

struct B2BService {
    struct ContactRequest: Encodable {
        let structure: String
        let name: String
        let email: String
        let phone: String?
        let residents: String?
        let message: String?
    }

    struct ContactResponse: Decodable {
        let success: Bool
        let message: String?
    }

    static func submitContact(_ request: ContactRequest) async throws -> String {
        let response: ContactResponse = try await BackendAPIClient.postJSON(
            path: "api/b2b/contact",
            body: request
        )
        guard response.success else { throw B2BError.submitFailed }
        return response.message ?? "Demande envoyée"
    }

    enum B2BError: Error { case submitFailed }
}
