package store.inferencevision.monadmin.service

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import store.inferencevision.monadmin.data.Persistence

/** Helper↔senior linking codes via the backend. Port of iOS `LinkingService`. */
object LinkingService {
    @Serializable private data class GenerateRequest(val helperName: String, val helperPhone: String? = null)
    @Serializable data class GenerateResult(
        val success: Boolean,
        val code: String? = null,
        val expiresAt: String? = null,
        val expiresIn: Long? = null,
    )

    @Serializable private data class ValidateRequest(val code: String)
    @Serializable data class ValidateResult(
        val success: Boolean,
        val helperName: String? = null,
        val helperPhone: String? = null,
    )

    suspend fun generateCode(helperName: String, helperPhone: String? = null): GenerateResult {
        val body = Persistence.json.encodeToString(GenerateRequest(helperName, helperPhone))
        val resp = BackendAPIClient.postRaw("api/linking/generate", body)
        return BackendAPIClient.decode(resp)
    }

    suspend fun validateCode(code: String): ValidateResult {
        val body = Persistence.json.encodeToString(ValidateRequest(code))
        val resp = BackendAPIClient.postRaw("api/linking/validate", body)
        return BackendAPIClient.decode(resp)
    }
}
