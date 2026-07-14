package store.inferencevision.monadmin.service

import android.graphics.Bitmap
import android.util.Base64
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.AnalysisResult
import store.inferencevision.monadmin.model.AppLanguage
import store.inferencevision.monadmin.model.DocumentCategory
import store.inferencevision.monadmin.model.GeneratedResponse
import store.inferencevision.monadmin.model.UrgenceLevel
import store.inferencevision.monadmin.model.UserProfile
import java.io.ByteArrayOutputStream
import kotlin.math.max

/**
 * AI document analysis + reply generation. Port of iOS `AIService`. Analyzes via
 * the backend `ai/*` endpoints; falls back to a local mock / letter when no
 * backend is configured. (The iOS on-device Vision path is replaced here by the
 * backend-or-mock flow; ML Kit could slot in where noted.)
 */
object AIService {

    @Serializable private data class AnalyzeRequest(val imageBase64: String, val language: String)
    @Serializable private data class AnalyzeEnvelope(val success: Boolean, val result: AnalysisResult? = null)

    @Serializable private data class AdminDocumentPayload(
        val id: Long, val type: String, val organisme: String, val titre: String,
        val urgence: String, val urgenceLabel: String, val montant: String?, val dateLimite: String?,
        val explication: String, val action: String, val categorie: String,
        val dateAjout: String, val contenuBrut: String?,
    )
    @Serializable private data class UserInfoPayload(val prenom: String, val nom: String, val adresse: String)
    @Serializable private data class GenerateRequest(
        val document: AdminDocumentPayload, val userInfo: UserInfoPayload, val language: String,
    )
    @Serializable private data class GenerateEnvelope(val success: Boolean, val result: GeneratedResponse? = null)

    class AIServiceError(msg: String) : Exception(msg)

    /** Analyze a scanned document. Downscales to ≤2000px, tries backend, else mock. */
    suspend fun analyze(image: Bitmap, language: AppLanguage = AppLanguage.FR): AnalysisResult {
        val prepared = downscaled(image, 2000)
        if (AppConfig.isBackendEnabled) {
            val jpeg = ByteArrayOutputStream().use { out ->
                prepared.compress(Bitmap.CompressFormat.JPEG, 70, out); out.toByteArray()
            }
            val b64 = Base64.encodeToString(jpeg, Base64.NO_WRAP)
            val bodyJson = Persistence_json_encode(AnalyzeRequest(b64, language.code))
            val resp = BackendAPIClient.postRaw("ai/analyze", bodyJson)
            val env = BackendAPIClient.decode<AnalyzeEnvelope>(resp)
            if (env.success && env.result != null) return env.result
            throw AIServiceError("serverError")
        }
        return mockAnalysis(language)
    }

    /** Generate a reply letter. Uses backend, else a local French fallback. */
    suspend fun generateResponse(
        document: AdminDocument,
        user: UserProfile,
        language: AppLanguage = AppLanguage.FR,
    ): GeneratedResponse {
        if (AppConfig.isBackendEnabled) {
            val payload = AdminDocumentPayload(
                id = document.id, type = document.type, organisme = document.organisme,
                titre = document.titre, urgence = document.urgence.raw, urgenceLabel = document.urgenceLabel,
                montant = document.montant, dateLimite = document.dateLimite, explication = document.explication,
                action = document.action, categorie = document.categorie.raw, dateAjout = document.dateAjout,
                contenuBrut = document.contenuBrut,
            )
            val body = GenerateRequest(
                payload,
                UserInfoPayload(user.prenom, user.nom, user.adresse),
                language.code,
            )
            runCatching {
                val resp = BackendAPIClient.postRaw("ai/generate-response", Persistence_json_encode(body))
                val env = BackendAPIClient.decode<GenerateEnvelope>(resp)
                if (env.success && env.result != null) return env.result
            }
        }
        return fallbackResponse(document, user)
    }

    fun processVoiceCommand(
        transcription: String,
        documentsCount: Int,
        language: AppLanguage = AppLanguage.FR,
    ): VoiceCommandResult =
        VoiceCommandProcessor.process(transcription, documentsCount, language)

    fun generateTemplates(document: AdminDocument, user: UserProfile): List<ResponseTemplate> =
        ResponseTemplate.generate(document, user)

    // --- fallbacks ---------------------------------------------------------

    private fun mockAnalysis(@Suppress("UNUSED_PARAMETER") language: AppLanguage): AnalysisResult =
        AnalysisResult(
            type = "Facture",
            organisme = "Engie",
            titre = "Facture de régularisation",
            categorie = DocumentCategory.ENERGIE,
            urgence = UrgenceLevel.ORANGE,
            urgenceLabel = "Cette semaine",
            montant = "89,50 €",
            dateLimite = "25 juin 2026",
            explication = "C'est votre facture d'électricité. Vous devez régler 89,50 €.",
            action = "Payer avant la date limite",
            contenuBrut = null,
        )

    private fun fallbackResponse(document: AdminDocument, user: UserProfile): GeneratedResponse =
        GeneratedResponse(
            objet = "Réponse — ${document.titre}",
            corps = "Madame, Monsieur,\n\nJe fais suite à votre courrier concernant ${document.titre}.\n\n${document.action}\n",
            signature = "Cordialement,\n${user.prenom} ${user.nom}",
        )

    private fun downscaled(image: Bitmap, maxDimension: Int): Bitmap {
        val longest = max(image.width, image.height)
        if (longest <= maxDimension) return image
        val ratio = maxDimension.toFloat() / longest
        return Bitmap.createScaledBitmap(
            image, (image.width * ratio).toInt(), (image.height * ratio).toInt(), true,
        )
    }

    private inline fun <reified T> Persistence_json_encode(value: T): String =
        store.inferencevision.monadmin.data.Persistence.json.encodeToString(value)
}

// MARK: - Response templates (port of iOS ResponseTemplate)

data class ResponseTemplate(
    val id: String,
    val label: String,
    val description: String,
    val symbolName: String,
    val subject: String,
    val body: String,
) {
    companion object {
        fun generate(document: AdminDocument, user: UserProfile): List<ResponseTemplate> {
            val org = document.organisme
            val titre = document.titre
            val fullName = if (user.nom.isEmpty()) user.prenom else "${user.prenom} ${user.nom}"
            val salut = "Madame, Monsieur,"
            val close = "Veuillez agréer, Madame, Monsieur, l'expression de mes salutations distinguées,\n$fullName"

            return listOf(
                ResponseTemplate(
                    "accept", "Accepter", "Confirmer un accord ou une décision",
                    "checkmark.circle.fill", "Accord — $titre",
                    "$salut\n\nJe fais suite à votre courrier concernant $titre et vous confirme mon accord.\n\nJe prends bonne note des conditions mentionnées et y souscris sans réserve.\n\n$close",
                ),
                ResponseTemplate(
                    "refuse", "Refuser", "Contester ou refuser une décision",
                    "xmark.circle.fill", "Refus — $titre",
                    "$salut\n\nJe fais suite à votre courrier de $org concernant $titre.\n\nJe me permets de refuser cette décision pour les raisons suivantes : [précisez les raisons].\n\nJe vous demande de bien vouloir réexaminer ce dossier.\n\n$close",
                ),
                ResponseTemplate(
                    "info", "Demander infos", "Solliciter des précisions complémentaires",
                    "questionmark.circle.fill", "Demande d'information — $titre",
                    "$salut\n\nJ'ai bien reçu votre courrier concernant $titre.\n\nAfin d'y donner suite dans les meilleures conditions, je souhaiterais obtenir les précisions suivantes :\n- [Précisez vos questions]\n\n$close",
                ),
                ResponseTemplate(
                    "confirm", "Confirmer réception", "Accuser réception d'un courrier",
                    "envelope.badge.fill", "Accusé de réception — $titre",
                    "$salut\n\nJe vous confirme avoir bien reçu votre courrier concernant $titre.\n\nJe reviendrai vers vous dans les meilleurs délais.\n\n$close",
                ),
                ResponseTemplate(
                    "delay", "Demander un délai", "Reporter la date limite",
                    "clock.fill", "Demande de délai — $titre",
                    "$salut\n\nJe fais suite à votre courrier concernant $titre.\n\nEn raison de [précisez les raisons], je me permets de vous solliciter pour un délai supplémentaire de [durée].\n\nJe reste bien entendu disponible pour tout renseignement complémentaire.\n\n$close",
                ),
                ResponseTemplate(
                    "complaint", "Réclamation", "Formuler une réclamation formelle",
                    "exclamationmark.triangle.fill", "Réclamation — $titre",
                    "$salut\n\nJe me permets de vous adresser une réclamation concernant $titre.\n\n[Décrivez précisément le problème rencontré et vos attentes]\n\nJe vous demande de traiter cette réclamation dans les meilleurs délais et de me tenir informé(e) des suites données.\n\n$close",
                ),
            )
        }
    }
}

// MARK: - Voice command processing (port of iOS VoiceCommandProcessor)

enum class VoiceNavigation { OPEN_SCANNER, OPEN_LAST_DOCUMENT }

data class VoiceCommandResult(
    val intention: String,
    val response: String,
    val navigation: VoiceNavigation?,
)

object VoiceCommandProcessor {
    fun process(transcription: String, documentsCount: Int, language: AppLanguage): VoiceCommandResult {
        val text = transcription.lowercase()
        if (text.contains("scanner") || text.contains("photo")) {
            return VoiceCommandResult("scanner", L10n.t("voice.go_scanner", language), VoiceNavigation.OPEN_SCANNER)
        }
        if (text.contains("lis") && (text.contains("dernier") || text.contains("récent")) && documentsCount > 0) {
            return VoiceCommandResult("read", L10n.t("voice.read_last", language), VoiceNavigation.OPEN_LAST_DOCUMENT)
        }
        if (text.contains("aide") || text.contains("help")) {
            return VoiceCommandResult("help", L10n.t("voice.help", language), null)
        }
        return VoiceCommandResult("unknown", L10n.t("voice.unknown", language), null)
    }
}
