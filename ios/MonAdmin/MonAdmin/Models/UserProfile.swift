import Foundation

struct UserProfile: Codable, Sendable {
    var prenom: String
    var nom: String
    var telephone: String
    var adresse: String
    var avatarSymbol: String

    static let `default` = UserProfile(
        prenom: "Marie",
        nom: "",
        telephone: "",
        adresse: "",
        avatarSymbol: "person.crop.circle.fill"
    )
}

enum FontSizeSetting: String, Codable, CaseIterable {
    case normal, grand, tresGrand = "tres_grand"

    var multiplier: CGFloat {
        switch self {
        case .normal: 1.0
        case .grand: 1.15
        case .tresGrand: 1.3
        }
    }

    var label: String {
        switch self {
        case .normal: "Normal"
        case .grand: "Grand"
        case .tresGrand: "Très grand"
        }
    }
}

struct SettingsSnapshot: Codable, Sendable {
    var language: AppLanguage
    var profile: UserProfile
    var fontSize: FontSizeSetting
    var modeSombre: Bool
    var contrasteEleve: Bool
    var onboardingComplete: Bool
    var notificationsActives: Bool
    var vitesseVocale: String
}
