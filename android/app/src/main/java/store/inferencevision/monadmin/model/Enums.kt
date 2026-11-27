package store.inferencevision.monadmin.model

import androidx.compose.ui.graphics.Color
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import store.inferencevision.monadmin.l10n.L10n

/**
 * Urgency level of an administrative document — drives colour, icon and label.
 * Mirrors `UrgenceLevel` (iOS).
 */
@Serializable
enum class UrgenceLevel(val raw: String) {
    @SerialName("vert") VERT("vert"),
    @SerialName("orange") ORANGE("orange"),
    @SerialName("rouge") ROUGE("rouge");

    /** French default; prefer [localizedLabel] for display. */
    val label: String
        get() = when (this) {
            VERT -> "Pas urgent"
            ORANGE -> "Cette semaine"
            ROUGE -> "Urgent"
        }

    fun localizedLabel(language: AppLanguage): String =
        L10n.t("urgence.$raw", language)

    /** Colour for the badge / accents (light & dark share these ink-system values). */
    fun color(): Color = when (this) {
        VERT -> Color(0xFF059669)
        ORANGE -> Color(0xFFD97706)
        ROUGE -> Color(0xFFDC2626)
    }

    companion object {
        fun fromRaw(value: String?): UrgenceLevel =
            entries.firstOrNull { it.raw == value } ?: VERT
    }
}

/**
 * Document category used for the filter chips. Mirrors `DocumentCategory` (iOS).
 * `TOUS` is the "all" filter.
 */
@Serializable
enum class DocumentCategory(val raw: String) {
    @SerialName("tous") TOUS("tous"),
    @SerialName("sante") SANTE("sante"),
    @SerialName("energie") ENERGIE("energie"),
    @SerialName("pension") PENSION("pension"),
    @SerialName("banque") BANQUE("banque"),
    @SerialName("impots") IMPOTS("impots"),
    @SerialName("assurance") ASSURANCE("assurance"),
    @SerialName("juridique") JURIDIQUE("juridique"),
    @SerialName("medical") MEDICAL("medical");

    val label: String
        get() = when (this) {
            TOUS -> "Tous"
            SANTE -> "Santé"
            ENERGIE -> "Énergie"
            PENSION -> "Pension"
            BANQUE -> "Banque"
            IMPOTS -> "Impôts"
            ASSURANCE -> "Assurance"
            JURIDIQUE -> "Juridique"
            MEDICAL -> "Médical"
        }

    fun localizedLabel(language: AppLanguage): String =
        L10n.t("category.$raw", language)

    companion object {
        fun fromRaw(value: String?): DocumentCategory =
            entries.firstOrNull { it.raw == value } ?: TOUS
    }
}

/** Supported UI languages. Mirrors `AppLanguage` (iOS). */
@Serializable
enum class AppLanguage(val code: String) {
    @SerialName("fr") FR("fr"),
    @SerialName("en") EN("en"),
    @SerialName("es") ES("es"),
    @SerialName("de") DE("de"),
    @SerialName("it") IT("it"),
    @SerialName("pt") PT("pt");

    val displayName: String
        get() = when (this) {
            FR -> "Français"
            EN -> "English"
            ES -> "Español"
            DE -> "Deutsch"
            IT -> "Italiano"
            PT -> "Português"
        }

    /** English name of the language, to instruct a model which language to answer in. */
    val englishName: String
        get() = when (this) {
            FR -> "French"
            EN -> "English"
            ES -> "Spanish"
            DE -> "German"
            IT -> "Italian"
            PT -> "Portuguese"
        }

    /** Well-known issuing bodies of each language's primary market — steers AI extraction. */
    val commonOrganismes: String
        get() = when (this) {
            FR -> "CPAM, Ameli, CAF, Impôts/DGFIP, URSSAF, France Travail, EDF, Engie"
            EN -> "HMRC, NHS, DWP, Council Tax, DVLA, TV Licensing, British Gas"
            ES -> "Seguridad Social, Agencia Tributaria (Hacienda), DGT, INSS, Iberdrola, Endesa"
            DE -> "Finanzamt, Krankenkasse (AOK/TK), Deutsche Rentenversicherung, Bundesagentur für Arbeit, Rundfunkbeitrag, E.ON"
            IT -> "Agenzia delle Entrate, INPS, ASL, INAIL, Comune (IMU/TARI), Enel, Acea"
            PT -> "Segurança Social, Autoridade Tributária (Finanças), SNS, ADSE, EDP, Galp"
        }

    companion object {
        fun fromCode(value: String?): AppLanguage =
            entries.firstOrNull { it.code == value } ?: FR
    }
}

/** Subscription plan tier. Mirrors `PlanTier` (iOS). */
enum class PlanTier(val raw: String) {
    FREE("free"),
    ESSENTIAL("essential"),
    FAMILY("family");

    val isPremium: Boolean get() = this != FREE
    val isFamily: Boolean get() = this == FAMILY
}

/** Accessibility text-size setting. Mirrors `FontSizeSetting` (iOS). */
@Serializable
enum class FontSizeSetting(val raw: String, val multiplier: Float) {
    @SerialName("normal") NORMAL("normal", 1.0f),
    @SerialName("grand") GRAND("grand", 1.15f),
    @SerialName("tres_grand") TRES_GRAND("tres_grand", 1.3f);

    val label: String
        get() = when (this) {
            NORMAL -> "Normal"
            GRAND -> "Grand"
            TRES_GRAND -> "Très grand"
        }

    fun localizedLabel(language: AppLanguage): String = when (this) {
        NORMAL -> L10n.t("fontsize.normal", language)
        GRAND -> L10n.t("fontsize.grand", language)
        TRES_GRAND -> L10n.t("fontsize.tresGrand", language)
    }

    companion object {
        fun fromRaw(value: String?): FontSizeSetting =
            entries.firstOrNull { it.raw == value } ?: NORMAL
    }
}

/** Role of a family member. Mirrors `FamilyRole` (iOS). */
@Serializable
enum class FamilyRole(val raw: String) {
    @SerialName("owner") OWNER("owner"),
    @SerialName("helper") HELPER("helper"),
    @SerialName("viewer") VIEWER("viewer");

    val label: String
        get() = when (this) {
            OWNER -> "Propriétaire"
            HELPER -> "Aidant"
            VIEWER -> "Observateur"
        }

    fun localizedLabel(language: AppLanguage): String = L10n.t("role.$raw", language)
}

/** History action type. Mirrors `HistoryActionType` (iOS). */
@Serializable
enum class HistoryActionType(val raw: String) {
    @SerialName("scan") SCAN("scan"),
    @SerialName("view") VIEW("view"),
    @SerialName("archive") ARCHIVE("archive"),
    @SerialName("share") SHARE("share"),
    @SerialName("reminder_set") REMINDER_SET("reminder_set"),
    @SerialName("voice_query") VOICE_QUERY("voice_query"),
    @SerialName("response_generated") RESPONSE_GENERATED("response_generated"),
    @SerialName("premium_upgrade") PREMIUM_UPGRADE("premium_upgrade"),
    @SerialName("other") OTHER("other");
}
