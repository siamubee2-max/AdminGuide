import Foundation

/// Actions proposées pour un document. Les valeurs brutes sont les codes renvoyés
/// par la fonction Edge `ai` (champ `actions`). Ne pas les renommer sans mettre à
/// jour `supabase/functions/ai/analysisSchema.ts`.
enum DocumentAction: String, Codable, CaseIterable, Sendable {
    case payer
    case envoyer
    case contester
    case appeler
    case conserver
    case prendreRdv = "prendre_rdv"
    case fournirJustificatif = "fournir_justificatif"
    case verifierArnaque = "verifier_arnaque"
    case ignorer

    /// Libellé français par défaut (même convention que `UrgenceLevel.label`).
    var label: String {
        switch self {
        case .payer: "Payer"
        case .envoyer: "Envoyer"
        case .contester: "Contester"
        case .appeler: "Appeler"
        case .conserver: "Conserver"
        case .prendreRdv: "Prendre RDV"
        case .fournirJustificatif: "Fournir un justificatif"
        case .verifierArnaque: "Vérifier si arnaque"
        case .ignorer: "Ignorer"
        }
    }

    /// Libellé localisé via `L10n` (clés `action.<rawValue>`).
    func localizedLabel(_ language: AppLanguage) -> String {
        L10n.t("action.\(rawValue)", language: language)
    }

    var symbolName: String {
        switch self {
        case .payer: "eurosign.circle.fill"
        case .envoyer: "paperplane.fill"
        case .contester: "exclamationmark.bubble.fill"
        case .appeler: "phone.fill"
        case .conserver: "archivebox.fill"
        case .prendreRdv: "calendar.badge.plus"
        case .fournirJustificatif: "doc.text.fill"
        case .verifierArnaque: "shield.lefthalf.filled"
        case .ignorer: "xmark.circle"
        }
    }
}

/// Niveau de signaux de risque. `nil` = non évalué (analyse antérieure).
/// Ce n'est jamais un verdict : c'est une aide à la vérification.
enum ScamRiskLevel: String, Codable, Sendable {
    case aucun
    case aVerifier = "a_verifier"
    case eleve
}
