package store.inferencevision.monadmin.service

import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import okhttp3.Request
import okhttp3.RequestBody
import store.inferencevision.monadmin.data.Persistence
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.DocumentCategory
import store.inferencevision.monadmin.model.FamilyMember
import store.inferencevision.monadmin.model.FamilyRole
import store.inferencevision.monadmin.model.HistoryAction
import store.inferencevision.monadmin.model.HistoryActionType
import store.inferencevision.monadmin.model.SettingsSnapshot
import store.inferencevision.monadmin.model.UrgenceLevel

/**
 * Device-scoped PostgREST client. Port of iOS `SupabaseRESTClient`. Every method
 * returns null/empty and swallows errors when Supabase is not configured or a
 * call fails, so the stores transparently fall back to local caching.
 */
object SupabaseClient {
    private val json = Persistence.json

    val isEnabled: Boolean get() = AppConfig.isSupabaseEnabled

    // --- Row DTOs (snake_case columns) ------------------------------------

    @Serializable private data class DocumentRow(
        val id: Long? = null,
        val device_id: String,
        val type: String,
        val organisme: String,
        val titre: String,
        val urgence: String,
        val urgence_label: String? = null,
        val montant: String? = null,
        val date_limite: String? = null,
        val explication: String,
        val action: String,
        val categorie: String,
        val image_uri: String? = null,
        val date_ajout: String,
        val contenu_brut: String? = null,
    )

    @Serializable private data class HistoryRow(
        val id: String,
        val device_id: String,
        val type: String,
        val timestamp: Long,
        val title: String,
        val description: String? = null,
        val document_id: String? = null,
        val document_title: String? = null,
    )

    @Serializable private data class FamilyRow(
        val id: String,
        val device_id: String,
        val prenom: String,
        val nom: String? = null,
        val telephone: String? = null,
        val email: String? = null,
        val avatar: String? = null,
        val role: String,
        val date_ajout: String,
        val dernier_acces: String? = null,
        val notifications_actives: Boolean = true,
    )

    @Serializable private data class SettingsRow(val data: SettingsSnapshot)

    // --- Generic REST ------------------------------------------------------

    private suspend fun request(
        method: String,
        pathAndQuery: String,
        body: RequestBody? = null,
        prefer: String? = null,
        retryOn401: Boolean = true,
    ): Http.Response? {
        val base = AppConfig.supabaseURL ?: return null
        val anon = AppConfig.supabaseAnonKey ?: return null
        val token = SupabaseAuth.validAccessToken() ?: return null

        fun build(jwt: String): Request {
            val b = Request.Builder()
                .url("${base.trimEnd('/')}/rest/v1/$pathAndQuery")
                .header("apikey", anon)
                .header("Authorization", "Bearer $jwt")
                .header("Content-Type", "application/json")
            prefer?.let { b.header("Prefer", it) }
            when (method) {
                "GET" -> b.get()
                "POST" -> b.post(body ?: Http.jsonBody("{}"))
                "DELETE" -> b.delete(body)
                else -> b.method(method, body)
            }
            return b.build()
        }

        val resp = runCatching { Http.execute(build(token)) }.getOrNull() ?: return null
        if (resp.code == 401 && retryOn401) {
            val fresh = SupabaseAuth.forceRefresh() ?: return null
            return runCatching { Http.execute(build(fresh)) }.getOrNull()
        }
        return resp
    }

    // --- Documents ---------------------------------------------------------

    suspend fun fetchDocuments(): List<AdminDocument>? {
        val device = DeviceIdentity.id()
        val resp = request("GET", "documents?device_id=eq.$device&order=created_at.desc") ?: return null
        if (!resp.isSuccessful) return null
        val rows = runCatching { json.decodeFromString<List<DocumentRow>>(resp.body) }.getOrNull() ?: return null
        return rows.map { it.toModel() }
    }

    suspend fun upsertDocument(doc: AdminDocument) {
        val device = DeviceIdentity.id()
        val row = DocumentRow(
            id = if (doc.id > 0) doc.id else null,
            device_id = device, type = doc.type, organisme = doc.organisme, titre = doc.titre,
            urgence = doc.urgence.raw, urgence_label = doc.urgenceLabel, montant = doc.montant,
            date_limite = doc.dateLimite, explication = doc.explication, action = doc.action,
            categorie = doc.categorie.raw, image_uri = doc.imagePath, date_ajout = doc.dateAjout,
            contenu_brut = doc.contenuBrut,
        )
        request("POST", "documents", Http.jsonBody(json.encodeToString(listOf(row))),
            prefer = "resolution=merge-duplicates")
    }

    suspend fun deleteDocument(id: Long) {
        val device = DeviceIdentity.id()
        request("DELETE", "documents?id=eq.$id&device_id=eq.$device")
    }

    // --- History -----------------------------------------------------------

    suspend fun fetchHistory(): List<HistoryAction>? {
        val device = DeviceIdentity.id()
        val resp = request("GET", "history_actions?device_id=eq.$device&order=timestamp.desc&limit=500") ?: return null
        if (!resp.isSuccessful) return null
        val rows = runCatching { json.decodeFromString<List<HistoryRow>>(resp.body) }.getOrNull() ?: return null
        return rows.map {
            HistoryAction(
                id = it.id, type = HistoryActionType.entries.firstOrNull { t -> t.raw == it.type } ?: HistoryActionType.OTHER,
                timestamp = it.timestamp, title = it.title, description = it.description,
                documentID = it.document_id, documentTitle = it.document_title,
            )
        }
    }

    suspend fun insertHistory(action: HistoryAction) {
        val device = DeviceIdentity.id()
        val row = HistoryRow(
            id = action.id, device_id = device, type = action.type.raw, timestamp = action.timestamp,
            title = action.title, description = action.description, document_id = action.documentID,
            document_title = action.documentTitle,
        )
        request("POST", "history_actions", Http.jsonBody(json.encodeToString(listOf(row))),
            prefer = "resolution=merge-duplicates")
    }

    suspend fun clearHistory() {
        val device = DeviceIdentity.id()
        request("DELETE", "history_actions?device_id=eq.$device")
    }

    // --- Family ------------------------------------------------------------

    suspend fun fetchFamily(): List<FamilyMember>? {
        val device = DeviceIdentity.id()
        val resp = request("GET", "family_members?device_id=eq.$device&order=created_at.asc") ?: return null
        if (!resp.isSuccessful) return null
        val rows = runCatching { json.decodeFromString<List<FamilyRow>>(resp.body) }.getOrNull() ?: return null
        return rows.map {
            FamilyMember(
                id = it.id, prenom = it.prenom, nom = it.nom, telephone = it.telephone, email = it.email,
                avatarSymbol = it.avatar ?: "person.fill",
                role = FamilyRole.entries.firstOrNull { r -> r.raw == it.role } ?: FamilyRole.VIEWER,
                dateAjout = it.date_ajout, dernierAcces = it.dernier_acces,
                notificationsActives = it.notifications_actives,
            )
        }
    }

    suspend fun upsertFamily(member: FamilyMember) {
        val device = DeviceIdentity.id()
        val row = FamilyRow(
            id = member.id, device_id = device, prenom = member.prenom, nom = member.nom,
            telephone = member.telephone, email = member.email, avatar = member.avatarSymbol,
            role = member.role.raw, date_ajout = member.dateAjout, dernier_acces = member.dernierAcces,
            notifications_actives = member.notificationsActives,
        )
        request("POST", "family_members", Http.jsonBody(json.encodeToString(listOf(row))),
            prefer = "resolution=merge-duplicates")
    }

    suspend fun deleteFamily(id: String) {
        val device = DeviceIdentity.id()
        request("DELETE", "family_members?id=eq.$id&device_id=eq.$device")
    }

    // --- Settings ----------------------------------------------------------

    suspend fun fetchSettings(): SettingsSnapshot? {
        val device = DeviceIdentity.id()
        val resp = request("GET", "settings?device_id=eq.$device&select=data") ?: return null
        if (!resp.isSuccessful) return null
        val rows = runCatching { json.decodeFromString<List<SettingsRow>>(resp.body) }.getOrNull() ?: return null
        return rows.firstOrNull()?.data
    }

    suspend fun upsertSettings(snapshot: SettingsSnapshot) {
        val device = DeviceIdentity.id()
        val payload = buildString {
            append("[{\"device_id\":\"").append(device).append("\",\"data\":")
            append(json.encodeToString(snapshot))
            append("}]")
        }
        request("POST", "settings", Http.jsonBody(payload), prefer = "resolution=merge-duplicates")
    }

    // --- RPC (scan quota) --------------------------------------------------

    suspend fun rpcConsumeScan(): Int? = rpcInt("consume_scan")
    suspend fun rpcScanRemaining(): Int? = rpcInt("scan_remaining")

    private suspend fun rpcInt(fn: String): Int? {
        val resp = request("POST", "rpc/$fn", Http.jsonBody("{}")) ?: return null
        if (!resp.isSuccessful) return null
        return resp.body.trim().toIntOrNull()
    }

    private fun DocumentRow.toModel() = AdminDocument(
        id = id ?: 0L, type = type, organisme = organisme, titre = titre,
        urgence = UrgenceLevel.fromRaw(urgence), urgenceLabel = urgence_label ?: UrgenceLevel.fromRaw(urgence).label,
        montant = montant, dateLimite = date_limite, explication = explication, action = action,
        categorie = DocumentCategory.fromRaw(categorie), imagePath = image_uri, dateAjout = date_ajout,
        contenuBrut = contenu_brut,
    )
}
