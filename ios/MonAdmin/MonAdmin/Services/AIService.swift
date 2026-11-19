import Foundation
import UIKit

struct AIService {
    static let shared = AIService()

    struct AnalysisResult: Codable, Sendable, Hashable {
        var type: String
        var organisme: String
        var titre: String
        var categorie: DocumentCategory
        var urgence: UrgenceLevel
        var urgenceLabel: String
        var montant: String?
        var dateLimite: String?
        var explication: String
        var action: String
        var contenuBrut: String?
        var actions: [DocumentAction]?
        var scamRisk: ScamRiskLevel?
        var riskSignals: [String]?
        var familySummary: String?

        enum CodingKeys: String, CodingKey {
            case type, organisme, titre, categorie, urgence, montant, explication, action
            case urgenceLabel = "urgenceLabel"
            case dateLimite = "dateLimite"
            case contenuBrut = "contenuBrut"
            case actions
            case scamRisk = "niveauRisque"
            case riskSignals = "signauxRisque"
            case familySummary = "resumeProche"
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            type = try c.decode(String.self, forKey: .type)
            organisme = try c.decode(String.self, forKey: .organisme)
            titre = try c.decode(String.self, forKey: .titre)
            let cat = try c.decode(String.self, forKey: .categorie)
            categorie = DocumentCategory(rawValue: cat) ?? .tous
            let urg = try c.decode(String.self, forKey: .urgence)
            urgence = UrgenceLevel(rawValue: urg) ?? .vert
            urgenceLabel = (try? c.decode(String.self, forKey: .urgenceLabel)) ?? urgence.label
            montant = try? c.decode(String.self, forKey: .montant)
            dateLimite = try? c.decode(String.self, forKey: .dateLimite)
            explication = try c.decode(String.self, forKey: .explication)
            action = try c.decode(String.self, forKey: .action)
            contenuBrut = try? c.decode(String.self, forKey: .contenuBrut)
            // Champs « 6 questions ». Tolérant : une valeur inconnue ou absente donne nil.
            actions = (try? c.decode([String].self, forKey: .actions))?
                .compactMap { DocumentAction(rawValue: $0) }
            scamRisk = (try? c.decode(String.self, forKey: .scamRisk))
                .flatMap { ScamRiskLevel(rawValue: $0) }
            riskSignals = try? c.decode([String].self, forKey: .riskSignals)
            familySummary = try? c.decode(String.self, forKey: .familySummary)
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(type, forKey: .type)
            try c.encode(organisme, forKey: .organisme)
            try c.encode(titre, forKey: .titre)
            try c.encode(categorie.rawValue, forKey: .categorie)
            try c.encode(urgence.rawValue, forKey: .urgence)
            try c.encode(urgenceLabel, forKey: .urgenceLabel)
            try c.encodeIfPresent(montant, forKey: .montant)
            try c.encodeIfPresent(dateLimite, forKey: .dateLimite)
            try c.encode(explication, forKey: .explication)
            try c.encode(action, forKey: .action)
            try c.encodeIfPresent(contenuBrut, forKey: .contenuBrut)
            try c.encodeIfPresent(actions, forKey: .actions)
            try c.encodeIfPresent(scamRisk, forKey: .scamRisk)
            try c.encodeIfPresent(riskSignals, forKey: .riskSignals)
            try c.encodeIfPresent(familySummary, forKey: .familySummary)
        }
    }

    struct GeneratedResponse: Codable, Sendable {
        var objet: String
        var corps: String
        var signature: String
    }

    private struct AnalyzeRequest: Encodable {
        let imageBase64: String
        let language: String
    }

    private struct AnalyzeEnvelope: Decodable {
        let success: Bool
        let result: AnalysisResult?
    }

    private struct GenerateRequest: Encodable {
        let document: AdminDocumentPayload
        let userInfo: UserInfoPayload
        let language: String
    }

    private struct AdminDocumentPayload: Encodable {
        let id: Int64
        let type: String
        let organisme: String
        let titre: String
        let urgence: String
        let urgenceLabel: String
        let montant: String?
        let dateLimite: String?
        let explication: String
        let action: String
        let categorie: String
        let dateAjout: String
        let contenuBrut: String?

        init(_ doc: AdminDocument) {
            id = doc.id
            type = doc.type
            organisme = doc.organisme
            titre = doc.titre
            urgence = doc.urgence.rawValue
            urgenceLabel = doc.urgenceLabel
            montant = doc.montant
            dateLimite = doc.dateLimite
            explication = doc.explication
            action = doc.action
            categorie = doc.categorie.rawValue
            dateAjout = doc.dateAjout
            contenuBrut = doc.contenuBrut
        }
    }

    private struct UserInfoPayload: Encodable {
        let prenom: String
        let nom: String
        let adresse: String
    }

    private struct GenerateEnvelope: Decodable {
        let success: Bool
        let result: GeneratedResponse?
    }

    private struct SpeechRequest: Encodable {
        let audioBase64: String
        let language: String
    }

    private struct SpeechEnvelope: Decodable {
        let success: Bool
        let transcription: String?
    }

    private struct TTSRequest: Encodable {
        let text: String
        let language: String
    }

    private struct TTSEnvelope: Decodable {
        let success: Bool
        let audioBase64: String?
    }

    func analyze(image: UIImage, language: AppLanguage = .fr) async throws -> AnalysisResult {
        // Camera scans are huge (a full-res photo is ~7 MB in base64, over the
        // backend's 5 MB cap → the request would 413 and the scan would fail).
        // Downscale before upload — 2000px is plenty for the AI to read text.
        let prepared = Self.downscaled(image, maxDimension: 2000)

        // Privacy-first: analyze entirely on-device (Vision OCR + Foundation
        // Models) when available. The document never leaves the iPhone, there's
        // no API key, and no per-scan cost. Fall back to the backend proxy only
        // when on-device analysis is unavailable or fails.
        if OnDeviceAnalyzer.isAvailable,
           let onDevice = try? await OnDeviceAnalyzer.analyze(image: prepared, language: language) {
            return onDevice
        }

        guard let jpeg = prepared.jpegData(compressionQuality: 0.7) else {
            throw AIServiceError.encodingFailed
        }
        if APIConfig.isBackendEnabled {
            let body = AnalyzeRequest(imageBase64: jpeg.base64EncodedString(), language: language.rawValue)
            let envelope: AnalyzeEnvelope = try await BackendAPIClient.postJSON(path: "ai/analyze", body: body, baseURL: APIConfig.aiBaseURL)
            if envelope.success, let result = envelope.result { return result }
            throw AIServiceError.serverError
        }
        return mockAnalysis(language: language)
    }

    /// Scales an image down so its longest side is at most `maxDimension` (in
    /// pixels). Keeps the document legible for OCR while keeping the upload small.
    private static func downscaled(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let pixelW = image.size.width * image.scale
        let pixelH = image.size.height * image.scale
        let longest = max(pixelW, pixelH)
        guard longest > maxDimension else { return image }
        let ratio = maxDimension / longest
        let newSize = CGSize(width: pixelW * ratio, height: pixelH * ratio)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    func generateResponse(
        document: AdminDocument,
        user: UserProfile,
        language: AppLanguage = .fr
    ) async throws -> GeneratedResponse {
        if APIConfig.isBackendEnabled {
            let body = GenerateRequest(
                document: AdminDocumentPayload(document),
                userInfo: UserInfoPayload(prenom: user.prenom, nom: user.nom, adresse: user.adresse),
                language: language.rawValue
            )
            let envelope: GenerateEnvelope = try await BackendAPIClient.postJSON(path: "ai/generate-response", body: body, baseURL: APIConfig.aiBaseURL)
            if envelope.success, let result = envelope.result { return result }
        }
        return fallbackResponse(document: document, user: user, language: language)
    }

    func transcribe(audioBase64: String, language: AppLanguage = .fr) async throws -> String {
        let body = SpeechRequest(audioBase64: audioBase64, language: language.rawValue)
        let envelope: SpeechEnvelope = try await BackendAPIClient.postJSON(path: "ai/speech-to-text", body: body, baseURL: APIConfig.aiBaseURL)
        guard envelope.success, let text = envelope.transcription else { throw AIServiceError.serverError }
        return text
    }

    func synthesizeSpeech(text: String, language: AppLanguage = .fr) async throws -> Data {
        let body = TTSRequest(text: text, language: language.rawValue)
        let envelope: TTSEnvelope = try await BackendAPIClient.postJSON(path: "ai/text-to-speech", body: body, baseURL: APIConfig.aiBaseURL)
        guard envelope.success, let b64 = envelope.audioBase64, let data = Data(base64Encoded: b64) else {
            throw AIServiceError.serverError
        }
        return data
    }

    func processVoiceCommand(
        transcription: String,
        documentsCount: Int,
        language: AppLanguage = .fr
    ) -> VoiceCommandResult {
        VoiceCommandProcessor.process(transcription: transcription, documentsCount: documentsCount, language: language)
    }

    private func mockAnalysis(language: AppLanguage) -> AnalysisResult {
        AnalysisResult(
            type: L10n.t("mock.type", language: language),
            organisme: "Engie",
            titre: L10n.t("mock.titre", language: language),
            categorie: .energie,
            urgence: .orange,
            urgenceLabel: UrgenceLevel.orange.localizedLabel(language),
            montant: "89,50 €",
            dateLimite: "25 juin 2026",
            explication: L10n.t("mock.explication", language: language),
            action: L10n.t("mock.action", language: language),
            contenuBrut: nil
        )
    }

    private func fallbackResponse(document: AdminDocument, user: UserProfile, language: AppLanguage) -> GeneratedResponse {
        GeneratedResponse(
            objet: L10n.tf("fallback.subject", language: language, document.titre),
            corps: "\(L10n.t("fallback.greeting", language: language))\n\n\(L10n.tf("fallback.body", language: language, document.titre))\n\n\(document.action)\n",
            signature: "\(L10n.t("fallback.signoff", language: language))\n\(user.prenom) \(user.nom)"
        )
    }

    func generateTemplates(for document: AdminDocument, user: UserProfile, language: AppLanguage = .fr) -> [ResponseTemplate] {
        ResponseTemplate.generate(for: document, user: user, language: language)
    }

    enum AIServiceError: Error {
        case encodingFailed
        case serverError
    }
}

// MARK: - Response Templates

struct ResponseTemplate: Identifiable {
    let id: String
    let type: TemplateType
    let label: String
    let description: String
    let symbolName: String
    let subject: String
    let body: String

    enum TemplateType {
        case accept, refuse, infoRequest, confirm, delay, complaint
    }

    static func generate(for document: AdminDocument, user: UserProfile, language: AppLanguage) -> [ResponseTemplate] {
        let org = document.organisme
        let titre = document.titre
        let fullName = user.nom.isEmpty ? user.prenom : "\(user.prenom) \(user.nom)"
        let salut = "Madame, Monsieur,"
        let close = "Veuillez agréer, Madame, Monsieur, l'expression de mes salutations distinguées,\n\(fullName)"

        return [
            ResponseTemplate(
                id: "accept",
                type: .accept,
                label: "Accepter",
                description: "Confirmer un accord ou une décision",
                symbolName: "checkmark.circle.fill",
                subject: "Accord — \(titre)",
                body: "\(salut)\n\nJe fais suite à votre courrier concernant \(titre) et vous confirme mon accord.\n\nJe prends bonne note des conditions mentionnées et y souscris sans réserve.\n\n\(close)"
            ),
            ResponseTemplate(
                id: "refuse",
                type: .refuse,
                label: "Refuser",
                description: "Contester ou refuser une décision",
                symbolName: "xmark.circle.fill",
                subject: "Refus — \(titre)",
                body: "\(salut)\n\nJe fais suite à votre courrier de \(org) concernant \(titre).\n\nJe me permets de refuser cette décision pour les raisons suivantes : [précisez les raisons].\n\nJe vous demande de bien vouloir réexaminer ce dossier.\n\n\(close)"
            ),
            ResponseTemplate(
                id: "info",
                type: .infoRequest,
                label: "Demander infos",
                description: "Solliciter des précisions complémentaires",
                symbolName: "questionmark.circle.fill",
                subject: "Demande d'information — \(titre)",
                body: "\(salut)\n\nJ'ai bien reçu votre courrier concernant \(titre).\n\nAfin d'y donner suite dans les meilleures conditions, je souhaiterais obtenir les précisions suivantes :\n- [Précisez vos questions]\n\n\(close)"
            ),
            ResponseTemplate(
                id: "confirm",
                type: .confirm,
                label: "Confirmer réception",
                description: "Accuser réception d'un courrier",
                symbolName: "envelope.badge.fill",
                subject: "Accusé de réception — \(titre)",
                body: "\(salut)\n\nJe vous confirme avoir bien reçu votre courrier concernant \(titre).\n\nJe reviendrai vers vous dans les meilleurs délais.\n\n\(close)"
            ),
            ResponseTemplate(
                id: "delay",
                type: .delay,
                label: "Demander un délai",
                description: "Reporter la date limite",
                symbolName: "clock.fill",
                subject: "Demande de délai — \(titre)",
                body: "\(salut)\n\nJe fais suite à votre courrier concernant \(titre).\n\nEn raison de [précisez les raisons], je me permets de vous solliciter pour un délai supplémentaire de [durée].\n\nJe reste bien entendu disponible pour tout renseignement complémentaire.\n\n\(close)"
            ),
            ResponseTemplate(
                id: "complaint",
                type: .complaint,
                label: "Réclamation",
                description: "Formuler une réclamation formelle",
                symbolName: "exclamationmark.triangle.fill",
                subject: "Réclamation — \(titre)",
                body: "\(salut)\n\nJe me permets de vous adresser une réclamation concernant \(titre).\n\n[Décrivez précisément le problème rencontré et vos attentes]\n\nJe vous demande de traiter cette réclamation dans les meilleurs délais et de me tenir informé(e) des suites données.\n\n\(close)"
            ),
        ]
    }
}

// Manual memberwise for AnalysisResult used in mock
extension AIService.AnalysisResult {
    init(
        type: String, organisme: String, titre: String, categorie: DocumentCategory,
        urgence: UrgenceLevel, urgenceLabel: String, montant: String?, dateLimite: String?,
        explication: String, action: String, contenuBrut: String?
    ) {
        self.type = type
        self.organisme = organisme
        self.titre = titre
        self.categorie = categorie
        self.urgence = urgence
        self.urgenceLabel = urgenceLabel
        self.montant = montant
        self.dateLimite = dateLimite
        self.explication = explication
        self.action = action
        self.contenuBrut = contenuBrut
    }
}

enum VoiceNavigation: Sendable {
    case openScanner
    case openLastDocument
}

struct VoiceCommandResult: Sendable {
    var intention: String
    var response: String
    var navigation: VoiceNavigation?
}

enum VoiceCommandProcessor {
    /// Intent keywords per language. Matching is `contains` over the lowercased
    /// transcription, so word stems ("escanea", "escanear" → "escane") work.
    private struct Keywords {
        let scan: [String]
        let read: [String]
        let readTarget: [String]
        let help: [String]
    }

    private static let keywords: [AppLanguage: Keywords] = [
        .fr: Keywords(scan: ["scanner", "scanne", "photo"],
                      read: ["lis", "lire", "lecture"],
                      readTarget: ["dernier", "récent"],
                      help: ["aide"]),
        .en: Keywords(scan: ["scan", "photo", "picture"],
                      read: ["read"],
                      readTarget: ["last", "latest", "recent"],
                      help: ["help"]),
        .es: Keywords(scan: ["escane", "escáner", "foto"],
                      read: ["lee", "leer", "léeme"],
                      readTarget: ["último", "ultima", "última", "reciente"],
                      help: ["ayuda"]),
        .de: Keywords(scan: ["scan", "foto"],
                      read: ["lies", "lesen", "vorlesen"],
                      readTarget: ["letzte", "neueste"],
                      help: ["hilfe"]),
        .it: Keywords(scan: ["scansion", "scanner", "foto"],
                      read: ["leggi", "leggere"],
                      readTarget: ["ultimo", "ultima", "recente"],
                      help: ["aiuto"]),
        .pt: Keywords(scan: ["escane", "digitaliz", "foto"],
                      read: ["leia", "ler", "lê"],
                      readTarget: ["último", "ultima", "última", "recente"],
                      help: ["ajuda"]),
    ]

    static func process(transcription: String, documentsCount: Int, language: AppLanguage) -> VoiceCommandResult {
        let text = transcription.lowercased()
        let kw = keywords[language] ?? keywords[.fr]!
        if kw.scan.contains(where: text.contains) {
            return VoiceCommandResult(
                intention: "scanner",
                response: L10n.t("voice.go_scanner", language: language),
                navigation: .openScanner
            )
        }
        if kw.read.contains(where: text.contains), kw.readTarget.contains(where: text.contains),
           documentsCount > 0 {
            return VoiceCommandResult(
                intention: "read",
                response: L10n.t("voice.read_last", language: language),
                navigation: .openLastDocument
            )
        }
        if kw.help.contains(where: text.contains) || text.contains("help") {
            return VoiceCommandResult(
                intention: "help",
                response: L10n.t("voice.help", language: language),
                navigation: nil
            )
        }
        return VoiceCommandResult(
            intention: "unknown",
            response: L10n.t("voice.unknown", language: language),
            navigation: nil
        )
    }
}
