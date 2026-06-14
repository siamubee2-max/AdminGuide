import Foundation

enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case fr
    case en
    case es
    case de

    var displayName: String {
        switch self {
        case .fr: "Français"
        case .en: "English"
        case .es: "Español"
        case .de: "Deutsch"
        }
    }
}

enum PlanTier: String, Sendable {
    case free
    case essential
    case family

    var isPremium: Bool { self != .free }
    var isFamily: Bool { self == .family }
}
