import Foundation

enum FamilyRole: String, Codable, Sendable, CaseIterable {
    case owner, helper, viewer

    /// French default. Prefer `localizedLabel(_:)` for display.
    var label: String {
        switch self {
        case .owner: "Propriétaire"
        case .helper: "Aidant"
        case .viewer: "Observateur"
        }
    }

    /// Localized role label routed through `L10n` (keys `role.<rawValue>`).
    func localizedLabel(_ language: AppLanguage) -> String {
        L10n.t("role.\(rawValue)", language: language)
    }
}

struct FamilyMember: Identifiable, Codable, Sendable, Hashable {
    var id: String
    var prenom: String
    var nom: String?
    var telephone: String?
    var email: String?
    var avatarSymbol: String
    var role: FamilyRole
    var dateAjout: String
    var dernierAcces: String?
    var notificationsActives: Bool

    init(
        id: String = UUID().uuidString,
        prenom: String,
        nom: String? = nil,
        telephone: String? = nil,
        email: String? = nil,
        avatarSymbol: String = "person.fill",
        role: FamilyRole = .viewer,
        dateAjout: String = AdminDocument.todayString(),
        dernierAcces: String? = nil,
        notificationsActives: Bool = true
    ) {
        self.id = id
        self.prenom = prenom
        self.nom = nom
        self.telephone = telephone
        self.email = email
        self.avatarSymbol = avatarSymbol
        self.role = role
        self.dateAjout = dateAjout
        self.dernierAcces = dernierAcces
        self.notificationsActives = notificationsActives
    }
}

struct SharedDocument: Identifiable, Codable, Sendable, Hashable {
    var documentID: Int64
    var sharedWith: [String]
    var sharedAt: String
    var message: String?
    var notified: Bool

    var id: Int64 { documentID }
}
