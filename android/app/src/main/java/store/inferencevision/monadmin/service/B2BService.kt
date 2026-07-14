package store.inferencevision.monadmin.service

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import store.inferencevision.monadmin.data.Persistence

/** B2B "Offre Pro" contact submission via the backend. Port of iOS `B2BService`. */
object B2BService {
    @Serializable
    data class ContactRequest(
        val structure: String,
        val name: String,
        val email: String,
        val phone: String? = null,
        val residents: String? = null,
        val message: String? = null,
    )

    @Serializable
    data class ContactResult(val success: Boolean, val message: String? = null)

    suspend fun submitContact(request: ContactRequest): ContactResult {
        val body = Persistence.json.encodeToString(request)
        val resp = BackendAPIClient.postRaw("api/b2b/contact", body)
        return BackendAPIClient.decode(resp)
    }
}
