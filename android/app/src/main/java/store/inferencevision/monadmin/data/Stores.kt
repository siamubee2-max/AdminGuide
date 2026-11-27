package store.inferencevision.monadmin.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.AnalysisResult
import store.inferencevision.monadmin.model.AppLanguage
import store.inferencevision.monadmin.model.DocumentSamples
import store.inferencevision.monadmin.model.FamilyMember
import store.inferencevision.monadmin.model.FontSizeSetting
import store.inferencevision.monadmin.model.HistoryAction
import store.inferencevision.monadmin.model.HistoryActionType
import store.inferencevision.monadmin.model.PlanTier
import store.inferencevision.monadmin.model.SettingsSnapshot
import store.inferencevision.monadmin.model.SharedDocument
import store.inferencevision.monadmin.model.UrgenceLevel
import store.inferencevision.monadmin.model.UserProfile
import store.inferencevision.monadmin.service.SupabaseClient
import java.util.Calendar
import java.util.TimeZone

/**
 * In-app settings + profile. Port of iOS `SettingsStore`. Persists a
 * [SettingsSnapshot] locally ("l99.settings") and mirrors to Supabase when on.
 */
class SettingsStore {
    var language by mutableStateOf(AppLanguage.FR)
        private set
    var profile by mutableStateOf(UserProfile.DEFAULT)
    var fontSize by mutableStateOf(FontSizeSetting.NORMAL)
    var modeSombre by mutableStateOf(false)
    var contrasteEleve by mutableStateOf(false)
    var onboardingComplete by mutableStateOf(false)
    var notificationsActives by mutableStateOf(true)
    var vitesseVocale by mutableStateOf("normal")

    fun setLanguage(value: AppLanguage) {
        language = value
        L10n.current = value
    }

    private fun snapshot() = SettingsSnapshot(
        language, profile, fontSize, modeSombre, contrasteEleve,
        onboardingComplete, notificationsActives, vitesseVocale,
    )

    private fun apply(s: SettingsSnapshot) {
        setLanguage(s.language)
        profile = s.profile
        fontSize = s.fontSize
        modeSombre = s.modeSombre
        contrasteEleve = s.contrasteEleve
        onboardingComplete = s.onboardingComplete
        notificationsActives = s.notificationsActives
        vitesseVocale = s.vitesseVocale
    }

    suspend fun load() {
        if (SupabaseClient.isEnabled) {
            SupabaseClient.fetchSettings()?.let { apply(it); Persistence.encode(Persistence.KEY_SETTINGS, it); return }
        }
        Persistence.decode<SettingsSnapshot>(Persistence.KEY_SETTINGS)?.let { apply(it) }
    }

    suspend fun persist() {
        val snap = snapshot()
        Persistence.encode(Persistence.KEY_SETTINGS, snap)
        if (SupabaseClient.isEnabled) runCatching { SupabaseClient.upsertSettings(snap) }
    }

    suspend fun completeOnboarding(prenom: String) {
        profile = profile.copy(prenom = prenom.ifBlank { "Marie" })
        onboardingComplete = true
        persist()
    }
}

/** The user's documents. Port of iOS `DocumentStore`. */
class DocumentStore {
    val documents = mutableStateListOf<AdminDocument>()
    var isLoading by mutableStateOf(false)
        private set

    val urgentCount: Int get() = documents.count { it.urgence == UrgenceLevel.ROUGE }

    fun document(id: Long): AdminDocument? = documents.firstOrNull { it.id == id }

    suspend fun load(language: AppLanguage) {
        isLoading = true
        try {
            val remote = if (SupabaseClient.isEnabled) runCatching { SupabaseClient.fetchDocuments() }.getOrNull() else null
            if (remote != null && remote.isNotEmpty()) {
                setAll(remote); cache(); return
            }
            val cached = Persistence.decode<List<AdminDocument>>(Persistence.KEY_DOCUMENTS)
            if (cached != null && cached.isNotEmpty()) setAll(cached)
            else setAll(DocumentSamples.samples(language))
        } finally {
            isLoading = false
        }
    }

    suspend fun add(doc: AdminDocument, history: HistoryStore) {
        documents.add(0, doc)
        cache()
        history.log(HistoryActionType.SCAN, "Document scanné", desc = doc.titre, document = doc)
        if (SupabaseClient.isEnabled) {
            runCatching { SupabaseClient.upsertDocument(doc) }
            if (doc.id < 0) runCatching { SupabaseClient.fetchDocuments() }?.getOrNull()?.let { if (it.isNotEmpty()) { setAll(it); cache() } }
        }
    }

    suspend fun addFromAnalysis(result: AnalysisResult, imagePath: String?, history: HistoryStore): AdminDocument {
        val doc = AdminDocument.make(
            type = result.type, organisme = result.organisme, titre = result.titre,
            urgence = result.urgence, urgenceLabel = result.urgenceLabel, montant = result.montant,
            dateLimite = result.dateLimite, explication = result.explication, action = result.action,
            categorie = result.categorie, imagePath = imagePath, contenuBrut = result.contenuBrut,
        )
        add(doc, history)
        return doc
    }

    suspend fun remove(id: Long) {
        documents.removeAll { it.id == id }
        cache()
        if (SupabaseClient.isEnabled) runCatching { SupabaseClient.deleteDocument(id) }
    }

    private fun setAll(list: List<AdminDocument>) {
        documents.clear(); documents.addAll(list)
    }

    private fun cache() = Persistence.encode(Persistence.KEY_DOCUMENTS, documents.toList())
}

/** Action log (max 500). Port of iOS `HistoryStore`. */
class HistoryStore {
    val actions = mutableStateListOf<HistoryAction>()
    private val maxCount = 500

    suspend fun load() {
        val remote = if (SupabaseClient.isEnabled) runCatching { SupabaseClient.fetchHistory() }.getOrNull() else null
        if (remote != null) { setAll(remote); return }
        Persistence.decode<List<HistoryAction>>(Persistence.KEY_HISTORY)?.let { setAll(it) }
    }

    suspend fun log(
        type: HistoryActionType,
        title: String,
        desc: String? = null,
        document: AdminDocument? = null,
    ) {
        val action = HistoryAction(
            type = type, title = title, description = desc,
            documentID = document?.id?.toString(), documentTitle = document?.titre,
        )
        actions.add(0, action)
        while (actions.size > maxCount) actions.removeAt(actions.size - 1)
        save()
        if (SupabaseClient.isEnabled) runCatching { SupabaseClient.insertHistory(action) }
    }

    suspend fun clear() {
        actions.clear()
        save()
        if (SupabaseClient.isEnabled) runCatching { SupabaseClient.clearHistory() }
    }

    private fun setAll(list: List<HistoryAction>) { actions.clear(); actions.addAll(list) }
    private fun save() = Persistence.encode(Persistence.KEY_HISTORY, actions.toList())
}

/** Family circle + document shares. Port of iOS `FamilyStore`. */
class FamilyStore {
    val members = mutableStateListOf<FamilyMember>()
    private val shares = HashMap<String, SharedDocument>()

    suspend fun load() {
        val remote = if (SupabaseClient.isEnabled) runCatching { SupabaseClient.fetchFamily() }.getOrNull() else null
        if (remote != null) setAll(remote)
        else Persistence.decode<List<FamilyMember>>(Persistence.KEY_FAMILY)?.let { setAll(it) }
        loadShares()
    }

    suspend fun add(member: FamilyMember) {
        members.add(member)
        save()
        if (SupabaseClient.isEnabled) runCatching { SupabaseClient.upsertFamily(member) }
    }

    suspend fun remove(id: String) {
        members.removeAll { it.id == id }
        save()
        if (SupabaseClient.isEnabled) runCatching { SupabaseClient.deleteFamily(id) }
    }

    fun shareDocument(documentID: Long, memberIDs: List<String>, message: String?) {
        shares[documentID.toString()] = SharedDocument(
            documentID = documentID, sharedWith = memberIDs,
            sharedAt = AdminDocument.todayString(), message = message, notified = false,
        )
        saveShares()
    }

    fun getShares(documentID: Long): SharedDocument? = shares[documentID.toString()]

    private fun setAll(list: List<FamilyMember>) { members.clear(); members.addAll(list) }
    private fun save() = Persistence.encode(Persistence.KEY_FAMILY, members.toList())
    private fun loadShares() {
        Persistence.decode<Map<String, SharedDocument>>(Persistence.KEY_SHARES)?.let {
            shares.clear(); shares.putAll(it)
        }
    }
    private fun saveShares() = Persistence.encode<Map<String, SharedDocument>>(Persistence.KEY_SHARES, shares.toMap())
}

/** Free-tier scan accounting (server-authoritative). Port of iOS `UsageStore`. */
class UsageStore {
    private val freeScanLimit = 2
    var scansThisMonth by mutableStateOf(0)
        private set
    private var serverRemaining: Int? = null

    fun load() {
        rolloverIfNeeded()
        scansThisMonth = Persistence.getInt(Persistence.KEY_SCANS, 0)
    }

    fun canScan(tier: PlanTier): Boolean {
        if (tier.isPremium) return true
        serverRemaining?.let { return it > 0 }
        return scansThisMonth < freeScanLimit
    }

    fun scansRemaining(tier: PlanTier): Int? {
        if (tier.isPremium) return null
        return serverRemaining ?: (freeScanLimit - scansThisMonth).coerceAtLeast(0)
    }

    suspend fun consume(tier: PlanTier): Boolean {
        if (tier.isPremium) return true
        if (SupabaseClient.isEnabled) {
            val remaining = runCatching { SupabaseClient.rpcConsumeScan() }.getOrNull()
            if (remaining != null) {
                serverRemaining = remaining
                scansThisMonth = (freeScanLimit - remaining).coerceAtLeast(0)
                Persistence.putInt(Persistence.KEY_SCANS, scansThisMonth)
                return remaining >= 0
            }
        }
        return if (scansThisMonth < freeScanLimit) {
            scansThisMonth += 1
            Persistence.putInt(Persistence.KEY_SCANS, scansThisMonth)
            true
        } else false
    }

    suspend fun refreshRemaining(tier: PlanTier) {
        if (tier.isPremium) return
        if (SupabaseClient.isEnabled) {
            runCatching { SupabaseClient.rpcScanRemaining() }.getOrNull()?.let {
                serverRemaining = it
                scansThisMonth = (freeScanLimit - it).coerceAtLeast(0)
                Persistence.putInt(Persistence.KEY_SCANS, scansThisMonth)
            }
        }
    }

    private fun rolloverIfNeeded() {
        val cal = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
        val monthKey = "${cal.get(Calendar.YEAR)}-${cal.get(Calendar.MONTH) + 1}"
        val stored = Persistence.getString(Persistence.KEY_SCAN_MONTH)
        if (stored != monthKey) {
            Persistence.putInt(Persistence.KEY_SCANS, 0)
            Persistence.putString(Persistence.KEY_SCAN_MONTH, monthKey)
        }
    }
}

/**
 * Subscription tier. Port of iOS `PremiumStore`. Billing (RevenueCat / Play
 * Billing) is not wired in this port: when not configured everything is
 * unlocked (tier = FAMILY), preserving the iOS dev behaviour so the app is fully
 * usable, and the paywall shows the "not configured" info state.
 */
class PremiumStore {
    var tier by mutableStateOf(PlanTier.FREE)
        private set

    val isBillingConfigured: Boolean = false // no billing key in this port

    fun configure() { /* no-op: billing SDK not integrated */ }

    fun refreshTier() {
        tier = if (isBillingConfigured) PlanTier.FREE else PlanTier.FAMILY
    }

    fun restorePurchases() { refreshTier() }

    fun tierLabel(): String = when (tier) {
        PlanTier.FREE -> "plan.free"
        PlanTier.ESSENTIAL -> "plan.essential"
        PlanTier.FAMILY -> "plan.family"
    }
}
