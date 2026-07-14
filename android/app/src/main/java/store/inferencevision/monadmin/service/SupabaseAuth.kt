package store.inferencevision.monadmin.service

import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import okhttp3.Request
import store.inferencevision.monadmin.data.Persistence

/**
 * Anonymous Supabase auth — one anon user per install, persisted + auto-refreshed.
 * Port of iOS `SupabaseAuth`. All methods no-op/return null when Supabase is
 * not configured.
 */
object SupabaseAuth {
    @Serializable private data class TokenResponse(
        val access_token: String? = null,
        val refresh_token: String? = null,
        val expires_in: Long? = null,
    )

    /** Returns a usable JWT, minting/refreshing as needed, or null if unavailable. */
    suspend fun validAccessToken(): String? {
        if (!AppConfig.isSupabaseEnabled) return null
        val expiresAt = Persistence.getLong(Persistence.KEY_SB_EXPIRES, 0)
        val now = System.currentTimeMillis() / 1000
        val access = Persistence.getString(Persistence.KEY_SB_ACCESS)
        if (access != null && expiresAt - now > 60) return access

        val refresh = Persistence.getString(Persistence.KEY_SB_REFRESH)
        return if (refresh != null) refreshToken(refresh) ?: signUpAnonymously()
        else signUpAnonymously()
    }

    suspend fun forceRefresh(): String? {
        val refresh = Persistence.getString(Persistence.KEY_SB_REFRESH) ?: return signUpAnonymously()
        return refreshToken(refresh) ?: signUpAnonymously()
    }

    private suspend fun signUpAnonymously(): String? {
        val base = AppConfig.supabaseURL ?: return null
        val anon = AppConfig.supabaseAnonKey ?: return null
        val req = Request.Builder()
            .url("${base.trimEnd('/')}/auth/v1/signup")
            .header("apikey", anon)
            .header("Content-Type", "application/json")
            .post(Http.jsonBody("{}"))
            .build()
        return runCatching {
            val resp = Http.execute(req)
            if (!resp.isSuccessful) return null
            store(Persistence.json.decodeFromString<TokenResponse>(resp.body))
        }.getOrNull()
    }

    private suspend fun refreshToken(refresh: String): String? {
        val base = AppConfig.supabaseURL ?: return null
        val anon = AppConfig.supabaseAnonKey ?: return null
        val req = Request.Builder()
            .url("${base.trimEnd('/')}/auth/v1/token?grant_type=refresh_token")
            .header("apikey", anon)
            .header("Content-Type", "application/json")
            .post(Http.jsonBody("""{"refresh_token":"$refresh"}"""))
            .build()
        return runCatching {
            val resp = Http.execute(req)
            if (!resp.isSuccessful) return null
            store(Persistence.json.decodeFromString<TokenResponse>(resp.body))
        }.getOrNull()
    }

    private fun store(token: TokenResponse): String? {
        val access = token.access_token ?: return null
        Persistence.putString(Persistence.KEY_SB_ACCESS, access)
        token.refresh_token?.let { Persistence.putString(Persistence.KEY_SB_REFRESH, it) }
        val expiresIn = token.expires_in ?: 3600
        Persistence.putLong(Persistence.KEY_SB_EXPIRES, System.currentTimeMillis() / 1000 + expiresIn)
        return access
    }
}
