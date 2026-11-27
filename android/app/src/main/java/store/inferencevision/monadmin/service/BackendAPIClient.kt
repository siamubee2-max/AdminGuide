package store.inferencevision.monadmin.service

import kotlinx.serialization.decodeFromString
import okhttp3.Request
import store.inferencevision.monadmin.data.Persistence

/** Thrown when a backend call is not possible / fails. Mirrors iOS `BackendError`. */
class BackendError(message: String) : Exception(message)

/**
 * Generic JSON POST client to the Hono backend (`ADMIN_API_BASE_URL`). Port of
 * iOS `BackendAPIClient`. Adds the `X-App-Key` header when configured. (App
 * Attest / Play Integrity headers are out of scope for this port.)
 */
object BackendAPIClient {
    suspend fun postRaw(path: String, jsonBody: String): String {
        val base = AppConfig.backendBaseURL
            ?: throw BackendError("Backend non configuré (ADMIN_API_BASE_URL)")
        val url = base.trimEnd('/') + "/" + path.trimStart('/')

        val builder = Request.Builder()
            .url(url)
            .post(Http.jsonBody(jsonBody))
            .header("Content-Type", "application/json")
        AppConfig.appAPIKey?.let { builder.header("X-App-Key", it) }

        val resp = Http.execute(builder.build())
        if (!resp.isSuccessful) throw BackendError("Erreur serveur (${resp.code})")
        return resp.body
    }

    inline fun <reified T> decode(body: String): T =
        Persistence.json.decodeFromString(body)
}
