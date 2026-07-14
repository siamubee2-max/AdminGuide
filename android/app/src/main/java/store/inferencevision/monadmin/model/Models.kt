package store.inferencevision.monadmin.model

import kotlinx.serialization.Serializable
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

/**
 * An administrative document the user scanned or that came from a sample set.
 * Mirrors `AdminDocument` (iOS).
 *
 * `id`: server id when > 0; **negative** ids are local-only placeholders that
 * get replaced once the row round-trips through Supabase.
 */
@Serializable
data class AdminDocument(
    val id: Long,
    val type: String,
    val organisme: String,
    val titre: String,
    val urgence: UrgenceLevel,
    val urgenceLabel: String,
    val montant: String? = null,
    val dateLimite: String? = null,
    val explication: String,
    val action: String,
    val categorie: DocumentCategory,
    val imagePath: String? = null,
    val dateAjout: String = todayString(),
    val contenuBrut: String? = null,
) {
    companion object {
        /** Mirrors `AdminDocument.todayString()` — a fr_FR medium date. */
        fun todayString(): String =
            SimpleDateFormat("d MMM yyyy", Locale.FRANCE).format(Date())

        fun make(
            id: Long? = null,
            type: String,
            organisme: String,
            titre: String,
            urgence: UrgenceLevel,
            urgenceLabel: String? = null,
            montant: String? = null,
            dateLimite: String? = null,
            explication: String,
            action: String,
            categorie: DocumentCategory,
            imagePath: String? = null,
            dateAjout: String = todayString(),
            contenuBrut: String? = null,
        ): AdminDocument = AdminDocument(
            id = id ?: LocalId.next(),
            type = type,
            organisme = organisme,
            titre = titre,
            urgence = urgence,
            urgenceLabel = urgenceLabel ?: urgence.label,
            montant = montant,
            dateLimite = dateLimite,
            explication = explication,
            action = action,
            categorie = categorie,
            imagePath = imagePath,
            dateAjout = dateAjout,
            contenuBrut = contenuBrut,
        )
    }
}

/**
 * Decrementing local-id generator (starts at -1). The persisted value lives in
 * DataStore; [attach] wires the backing store at app start. Mirrors
 * `AdminDocument.nextLocalID()` (UserDefaults "l99.doc.local_id").
 */
object LocalId {
    private var value: Long = -1
    private var onChange: ((Long) -> Unit)? = null

    fun attach(initial: Long, onChange: (Long) -> Unit) {
        this.value = if (initial < 0) initial else -1
        this.onChange = onChange
    }

    @Synchronized
    fun next(): Long {
        value -= 1
        onChange?.invoke(value)
        return value
    }
}

/** User profile. Mirrors `UserProfile` (iOS). */
@Serializable
data class UserProfile(
    val prenom: String = "Marie",
    val nom: String = "",
    val telephone: String = "",
    val adresse: String = "",
    val avatarSymbol: String = "person.crop.circle.fill",
) {
    companion object {
        val DEFAULT = UserProfile()
    }
}

/** Persisted settings blob. Mirrors `SettingsSnapshot` (iOS). */
@Serializable
data class SettingsSnapshot(
    val language: AppLanguage = AppLanguage.FR,
    val profile: UserProfile = UserProfile.DEFAULT,
    val fontSize: FontSizeSetting = FontSizeSetting.NORMAL,
    val modeSombre: Boolean = false,
    val contrasteEleve: Boolean = false,
    val onboardingComplete: Boolean = false,
    val notificationsActives: Boolean = true,
    val vitesseVocale: String = "normal",
)

/** A person in the user's family circle. Mirrors `FamilyMember` (iOS). */
@Serializable
data class FamilyMember(
    val id: String = UUID.randomUUID().toString(),
    val prenom: String,
    val nom: String? = null,
    val telephone: String? = null,
    val email: String? = null,
    val avatarSymbol: String = "person.fill",
    val role: FamilyRole = FamilyRole.VIEWER,
    val dateAjout: String = AdminDocument.todayString(),
    val dernierAcces: String? = null,
    val notificationsActives: Boolean = true,
)

/** A document shared with one or more family members. Mirrors `SharedDocument` (iOS). */
@Serializable
data class SharedDocument(
    val documentID: Long,
    val sharedWith: List<String>,
    val sharedAt: String,
    val message: String? = null,
    val notified: Boolean = false,
)

/** A logged user action. Mirrors `HistoryAction` (iOS). `timestamp` is epoch ms. */
@Serializable
data class HistoryAction(
    val id: String = UUID.randomUUID().toString(),
    val type: HistoryActionType,
    val timestamp: Long = System.currentTimeMillis(),
    val title: String,
    val description: String? = null,
    val documentID: String? = null,
    val documentTitle: String? = null,
)

/** AI analysis output, before it becomes a saved [AdminDocument]. Mirrors `AnalysisResult`. */
@Serializable
data class AnalysisResult(
    val type: String,
    val organisme: String,
    val titre: String,
    val categorie: DocumentCategory,
    val urgence: UrgenceLevel,
    val urgenceLabel: String,
    val montant: String? = null,
    val dateLimite: String? = null,
    val explication: String,
    val action: String,
    val contenuBrut: String? = null,
)

/** AI-generated letter reply. Mirrors `GeneratedResponse`. */
@Serializable
data class GeneratedResponse(
    val objet: String,
    val corps: String,
    val signature: String,
)
