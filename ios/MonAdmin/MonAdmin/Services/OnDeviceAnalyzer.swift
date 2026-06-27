import Foundation
import UIKit
import Vision
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Fully on-device document analysis: Vision OCR + Apple Foundation Models.
///
/// Sensitive administrative documents never leave the iPhone — there is no
/// network round trip and no API key. Requires iOS 26 with Apple Intelligence
/// enabled; callers fall back to the backend proxy when `isAvailable` is false
/// or `analyze` throws.
enum OnDeviceAnalyzer {

    enum OnDeviceError: Error { case unavailable, ocrEmpty, generationFailed }

    /// Whether on-device analysis can run right now.
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability,
               SystemLanguageModel.default.supportsLocale(Locale.current) {
                return true
            }
        }
        #endif
        return false
    }

    /// Analyze a scanned document entirely on-device. Throws `OnDeviceError`
    /// so the caller can fall back to the backend proxy.
    static func analyze(image: UIImage, language: AppLanguage) async throws -> AIService.AnalysisResult {
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *),
              case .available = SystemLanguageModel.default.availability else {
            throw OnDeviceError.unavailable
        }

        let text = try await recognizeText(in: image, language: language)
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 12 else {
            throw OnDeviceError.ocrEmpty
        }
        return try await generate(from: text, language: language)
        #else
        throw OnDeviceError.unavailable
        #endif
    }

    // MARK: - Vision OCR (on-device, all iOS versions)

    private static func recognizeText(in image: UIImage, language: AppLanguage) async throws -> String {
        guard let cgImage = image.cgImage else { throw OnDeviceError.ocrEmpty }
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest { request, error in
                    if let error {
                        continuation.resume(throwing: error)
                        return
                    }
                    let observations = request.results as? [VNRecognizedTextObservation] ?? []
                    let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                    continuation.resume(returning: lines.joined(separator: "\n"))
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                request.recognitionLanguages = visionLanguages(for: language)
                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func visionLanguages(for language: AppLanguage) -> [String] {
        switch language {
        case .fr: return ["fr-FR"]
        case .en: return ["en-US"]
        case .es: return ["es-ES"]
        case .de: return ["de-DE"]
        case .it: return ["it-IT"]
        case .pt: return ["pt-BR"]
        }
    }
}

// MARK: - Foundation Models guided generation (iOS 26+)

#if canImport(FoundationModels)
@available(iOS 26.0, *)
extension OnDeviceAnalyzer {

    /// Structured schema the on-device model fills in. `@Guide(.anyOf:)` pins
    /// `categorie`/`urgence` to the app's enum raw values so mapping is exact.
    @Generable
    fileprivate struct DocAnalysis {
        @Guide(description: "Type du document. Ex: Facture, Courrier, Convocation, Avis d'imposition, Mise en demeure, Relevé, Attestation")
        var type: String

        @Guide(description: "Organisme émetteur. Ex: EDF, Engie, Impôts, CPAM, Banque, Assurance")
        var organisme: String

        @Guide(description: "Titre court et clair du document, en quelques mots")
        var titre: String

        @Guide(description: "Catégorie du document",
               .anyOf(["tous", "sante", "energie", "pension", "banque", "impots", "assurance", "juridique", "medical"]))
        var categorie: String

        @Guide(description: "Niveau d'urgence: vert = rien à faire, orange = à traiter cette semaine, rouge = urgent / mise en demeure / huissier",
               .anyOf(["vert", "orange", "rouge"]))
        var urgence: String

        @Guide(description: "Montant à payer s'il figure sur le document (ex: 89,50 €), sinon une chaîne vide")
        var montant: String

        @Guide(description: "Date limite si elle figure (format: JJ mois AAAA), sinon une chaîne vide")
        var dateLimite: String

        @Guide(description: "Explication simple en 2 phrases maximum, pour une personne âgée, sans jargon administratif")
        var explication: String

        @Guide(description: "L'action concrète à faire, en une seule phrase")
        var action: String
    }

    /// Localized session instructions. Steers the model to answer in the
    /// user's language and recognise that market's common issuing bodies
    /// (the `@Guide` examples on `DocAnalysis` are compile-time and stay
    /// generic, so the country-specific hints live here, per call).
    fileprivate static func instructions(for language: AppLanguage) -> String {
        let orgs = language.commonOrganismes
        if language == .fr {
            return """
            Tu es AdminGuide, un assistant bienveillant qui explique des documents \
            administratifs à des personnes âgées. Analyse le texte fourni et renseigne \
            les champs demandés. Parle simplement, sans jargon, de façon rassurante. \
            Le champ « organisme » est l'émetteur du document — par exemple : \(orgs). \
            Réponds en français. DO NOT inventer d'informations absentes du document.
            """
        }
        let lang = language.englishName
        return """
        You are AdminGuide, a caring assistant who explains administrative \
        documents to elderly people. Analyze the provided text and fill in the \
        requested fields. Speak simply, without jargon, in a reassuring tone. \
        The "organisme" field is the document's issuer — for example: \(orgs). \
        Respond in \(lang). DO NOT invent information absent from the document.
        """
    }

    fileprivate static func generate(from documentText: String, language: AppLanguage) async throws -> AIService.AnalysisResult {
        // Instructions describe the role/format only. The OCR'd document is
        // untrusted content, so it goes in the prompt — never in instructions
        // (which sit above the guardrail boundary).
        let session = LanguageModelSession {
            instructions(for: language)
        }

        let prompt = "Voici le texte reconnu sur le document à analyser :\n\n\(documentText)"

        do {
            let response = try await session.respond(to: prompt, generating: DocAnalysis.self)
            return map(response.content, rawText: documentText)
        } catch {
            throw OnDeviceError.generationFailed
        }
    }

    fileprivate static func map(_ analysis: DocAnalysis, rawText: String) -> AIService.AnalysisResult {
        let urgence = UrgenceLevel(rawValue: analysis.urgence) ?? .vert
        let categorie = DocumentCategory(rawValue: analysis.categorie) ?? .tous

        func nilIfEmpty(_ value: String) -> String? {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return (trimmed.isEmpty || trimmed.lowercased() == "vide") ? nil : trimmed
        }

        return AIService.AnalysisResult(
            type: analysis.type,
            organisme: analysis.organisme,
            titre: analysis.titre,
            categorie: categorie,
            urgence: urgence,
            urgenceLabel: urgence.label,
            montant: nilIfEmpty(analysis.montant),
            dateLimite: nilIfEmpty(analysis.dateLimite),
            explication: analysis.explication,
            action: analysis.action,
            contenuBrut: rawText
        )
    }
}
#endif
