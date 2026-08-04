import Foundation
import SwiftUI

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

    /// Minimum Dynamic Type size enforced app-wide by this setting.
    /// `nil` = follow the system setting untouched. The app never *reduces*
    /// the size below what the user configured system-wide — see `AppFontScale`.
    var minimumTypeSize: DynamicTypeSize? {
        switch self {
        case .normal: nil
        case .grand: .xLarge
        case .tresGrand: .xxxLarge
        }
    }

    /// French default. Prefer `localizedLabel(_:)` for display.
    var label: String {
        switch self {
        case .normal: "Normal"
        case .grand: "Grand"
        case .tresGrand: "Très grand"
        }
    }

    /// Localized size label routed through `L10n` (keys `fontsize.<case>`).
    func localizedLabel(_ language: AppLanguage) -> String {
        switch self {
        case .normal: L10n.t("fontsize.normal", language: language)
        case .grand: L10n.t("fontsize.grand", language: language)
        case .tresGrand: L10n.t("fontsize.tresGrand", language: language)
        }
    }
}

/// App appearance choice. `.system` follows the device's light/dark setting —
/// the default, so a senior whose iPhone is already in dark mode isn't forced
/// into a bright screen.
enum AppearanceSetting: String, Codable, CaseIterable, Sendable {
    case system, clair, sombre

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .clair: .light
        case .sombre: .dark
        }
    }

    func localizedLabel(_ language: AppLanguage) -> String {
        switch self {
        case .system: L10n.t("appearance.system", language: language)
        case .clair: L10n.t("appearance.light", language: language)
        case .sombre: L10n.t("appearance.dark", language: language)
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
    /// Added after `modeSombre`; optional so snapshots persisted by older
    /// builds still decode (they fall back to `modeSombre` in `apply`).
    var apparence: AppearanceSetting?
}
