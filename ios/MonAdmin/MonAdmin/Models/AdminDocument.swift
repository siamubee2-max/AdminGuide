import Foundation

struct AdminDocument: Identifiable, Codable, Sendable, Hashable {
    var id: Int64
    var type: String
    var organisme: String
    var titre: String
    var urgence: UrgenceLevel
    var urgenceLabel: String
    var montant: String?
    var dateLimite: String?
    var explication: String
    var action: String
    var categorie: DocumentCategory
    var imagePath: String?
    var dateAjout: String
    var contenuBrut: String?

    init(
        id: Int64 = AdminDocument.nextLocalID(),
        type: String,
        organisme: String,
        titre: String,
        urgence: UrgenceLevel,
        urgenceLabel: String? = nil,
        montant: String? = nil,
        dateLimite: String? = nil,
        explication: String,
        action: String,
        categorie: DocumentCategory,
        imagePath: String? = nil,
        dateAjout: String = AdminDocument.todayString(),
        contenuBrut: String? = nil
    ) {
        self.id = id
        self.type = type
        self.organisme = organisme
        self.titre = titre
        self.urgence = urgence
        self.urgenceLabel = urgenceLabel ?? urgence.label
        self.montant = montant
        self.dateLimite = dateLimite
        self.explication = explication
        self.action = action
        self.categorie = categorie
        self.imagePath = imagePath
        self.dateAjout = dateAjout
        self.contenuBrut = contenuBrut
    }

    static func nextLocalID() -> Int64 {
        let key = "l99.doc.local_id"
        var value = UserDefaults.standard.object(forKey: key) as? Int64 ?? -1
        value -= 1
        UserDefaults.standard.set(value, forKey: key)
        return value
    }

    static func todayString() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateStyle = .medium
        return f.string(from: .now)
    }
}

extension AdminDocument {
    static let samples: [AdminDocument] = [
        AdminDocument(
            id: 1,
            type: "Courrier",
            organisme: "CPAM",
            titre: "Remboursement soins dentaires",
            urgence: .orange,
            dateLimite: "15 juin 2026",
            explication: "La CPAM vous demande d'envoyer une facture pour finaliser votre remboursement.",
            action: "Envoyer la facture avant la date limite",
            categorie: .sante
        ),
        AdminDocument(
            id: 2,
            type: "Facture",
            organisme: "EDF",
            titre: "Facture électricité — juin",
            urgence: .vert,
            explication: "Votre facture est disponible. Le prélèvement aura lieu automatiquement.",
            action: "Conserver pour vos archives",
            categorie: .energie
        ),
        AdminDocument(
            id: 3,
            type: "Avis",
            organisme: "Impôts",
            titre: "Avis de taxe foncière",
            urgence: .rouge,
            dateLimite: "10 juin 2026",
            explication: "Vous devez régler votre taxe foncière avant la date indiquée.",
            action: "Payer en ligne ou par chèque",
            categorie: .impots
        ),
    ]
}
