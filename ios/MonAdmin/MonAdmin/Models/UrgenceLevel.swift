import SwiftUI

enum UrgenceLevel: String, Codable, CaseIterable, Sendable {
    case vert
    case orange
    case rouge

    /// French default. Used as the stored fallback for `AdminDocument.urgenceLabel`
    /// and any non-localized call site. Prefer `localizedLabel(_:)` for display.
    var label: String {
        switch self {
        case .vert: "Pas urgent"
        case .orange: "Cette semaine"
        case .rouge: "Urgent"
        }
    }

    /// Localized badge label routed through `L10n` (keys `urgence.<rawValue>`).
    func localizedLabel(_ language: AppLanguage) -> String {
        L10n.t("urgence.\(rawValue)", language: language)
    }

    var symbolName: String {
        switch self {
        case .vert: "checkmark.circle.fill"
        case .orange: "clock.fill"
        case .rouge: "exclamationmark.triangle.fill"
        }
    }

    func color(_ scheme: ColorScheme) -> Color {
        switch self {
        case .vert: L99Theme.Colors.accent
        case .orange: Color(hex: 0xD97706)
        case .rouge: L99Theme.Colors.destructive
        }
    }
}

enum DocumentCategory: String, Codable, CaseIterable, Sendable {
    case tous, sante, energie, pension, banque, impots, assurance, juridique, medical

    /// French default. Prefer `localizedLabel(_:)` for display.
    var label: String {
        switch self {
        case .tous: "Tous"
        case .sante: "Santé"
        case .energie: "Énergie"
        case .pension: "Pension"
        case .banque: "Banque"
        case .impots: "Impôts"
        case .assurance: "Assurance"
        case .juridique: "Juridique"
        case .medical: "Médical"
        }
    }

    /// Localized filter-chip label routed through `L10n` (keys `category.<rawValue>`).
    func localizedLabel(_ language: AppLanguage) -> String {
        L10n.t("category.\(rawValue)", language: language)
    }

    var symbolName: String {
        switch self {
        case .tous: "tray.full.fill"
        case .sante: "cross.case.fill"
        case .energie: "bolt.fill"
        case .pension: "person.fill"
        case .banque: "building.columns.fill"
        case .impots: "chart.bar.doc.horizontal.fill"
        case .assurance: "house.fill"
        case .juridique: "scale.3d"
        case .medical: "stethoscope"
        }
    }
}
