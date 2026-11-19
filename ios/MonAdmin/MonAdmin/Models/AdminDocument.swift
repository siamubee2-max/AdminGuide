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
    /// Actions proposées, par ordre de priorité. `nil` pour les documents anciens.
    var actions: [DocumentAction]? = nil
    /// Signaux de risque factuels, jamais un verdict. `nil` si non évalué.
    var riskSignals: [String]? = nil
    var scamRisk: ScamRiskLevel? = nil
    /// Résumé à partager avec un proche.
    var familySummary: String? = nil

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
        contenuBrut: String? = nil,
        actions: [DocumentAction]? = nil,
        riskSignals: [String]? = nil,
        scamRisk: ScamRiskLevel? = nil,
        familySummary: String? = nil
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
        self.actions = actions
        self.riskSignals = riskSignals
        self.scamRisk = scamRisk
        self.familySummary = familySummary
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
    /// Vrai si l'analyse a fourni au moins un des champs « 6 questions ».
    var hasInsights: Bool {
        actions != nil || riskSignals != nil || scamRisk != nil || familySummary != nil
    }
}

extension AdminDocument {
    /// Market-appropriate demo documents shown to a brand-new user before their
    /// first scan. Mirrors the same trio in every language — a health
    /// reimbursement, an electricity bill, a property-tax notice — but with the
    /// issuing bodies and wording of each market. Translations for es/de/it/pt
    /// are first-pass and worth a native-speaker review.
    static func samples(for language: AppLanguage) -> [AdminDocument] {
        switch language {
        case .fr:
            return [
                AdminDocument(id: 1, type: "Courrier", organisme: "CPAM",
                    titre: "Remboursement soins dentaires", urgence: .orange,
                    dateLimite: "15 juin 2026",
                    explication: "La CPAM vous demande d'envoyer une facture pour finaliser votre remboursement.",
                    action: "Envoyer la facture avant la date limite", categorie: .sante),
                AdminDocument(id: 2, type: "Facture", organisme: "EDF",
                    titre: "Facture électricité — juin", urgence: .vert,
                    explication: "Votre facture est disponible. Le prélèvement aura lieu automatiquement.",
                    action: "Conserver pour vos archives", categorie: .energie),
                AdminDocument(id: 3, type: "Avis", organisme: "Impôts",
                    titre: "Avis de taxe foncière", urgence: .rouge,
                    dateLimite: "10 juin 2026",
                    explication: "Vous devez régler votre taxe foncière avant la date indiquée.",
                    action: "Payer en ligne ou par chèque", categorie: .impots),
            ]
        case .en:
            return [
                AdminDocument(id: 1, type: "Letter", organisme: "NHS",
                    titre: "Dental treatment refund", urgence: .orange,
                    dateLimite: "15 June 2026",
                    explication: "The NHS needs your receipt to finish processing your dental refund.",
                    action: "Send the receipt before the deadline", categorie: .sante),
                AdminDocument(id: 2, type: "Bill", organisme: "British Gas",
                    titre: "Electricity bill — June", urgence: .vert,
                    explication: "Your bill is ready. Payment will be taken automatically by direct debit.",
                    action: "Keep it for your records", categorie: .energie),
                AdminDocument(id: 3, type: "Notice", organisme: "Council Tax",
                    titre: "Council Tax bill", urgence: .rouge,
                    dateLimite: "10 June 2026",
                    explication: "You need to pay your Council Tax before the date shown.",
                    action: "Pay online or by cheque", categorie: .impots),
            ]
        case .es:
            return [
                AdminDocument(id: 1, type: "Carta", organisme: "Seguridad Social",
                    titre: "Reembolso de tratamiento dental", urgence: .orange,
                    dateLimite: "15 de junio de 2026",
                    explication: "La Seguridad Social necesita su factura para tramitar el reembolso dental.",
                    action: "Enviar la factura antes de la fecha límite", categorie: .sante),
                AdminDocument(id: 2, type: "Factura", organisme: "Iberdrola",
                    titre: "Factura de electricidad — junio", urgence: .vert,
                    explication: "Su factura está disponible. El cobro se hará automáticamente por domiciliación.",
                    action: "Guardar para su archivo", categorie: .energie),
                AdminDocument(id: 3, type: "Aviso", organisme: "Agencia Tributaria",
                    titre: "Aviso de IBI", urgence: .rouge,
                    dateLimite: "10 de junio de 2026",
                    explication: "Debe pagar el impuesto sobre bienes inmuebles antes de la fecha indicada.",
                    action: "Pagar por internet o en el banco", categorie: .impots),
            ]
        case .de:
            return [
                AdminDocument(id: 1, type: "Brief", organisme: "AOK",
                    titre: "Erstattung Zahnbehandlung", urgence: .orange,
                    dateLimite: "15. Juni 2026",
                    explication: "Die Krankenkasse benötigt Ihre Rechnung, um die Erstattung abzuschließen.",
                    action: "Rechnung vor dem Stichtag einsenden", categorie: .sante),
                AdminDocument(id: 2, type: "Rechnung", organisme: "E.ON",
                    titre: "Stromrechnung — Juni", urgence: .vert,
                    explication: "Ihre Rechnung liegt vor. Der Betrag wird automatisch per Lastschrift abgebucht.",
                    action: "Für Ihre Unterlagen aufbewahren", categorie: .energie),
                AdminDocument(id: 3, type: "Bescheid", organisme: "Finanzamt",
                    titre: "Grundsteuerbescheid", urgence: .rouge,
                    dateLimite: "10. Juni 2026",
                    explication: "Sie müssen die Grundsteuer bis zum angegebenen Datum bezahlen.",
                    action: "Online oder per Überweisung zahlen", categorie: .impots),
            ]
        case .it:
            return [
                AdminDocument(id: 1, type: "Lettera", organisme: "ASL",
                    titre: "Rimborso cure dentistiche", urgence: .orange,
                    dateLimite: "15 giugno 2026",
                    explication: "L'ASL ha bisogno della fattura per completare il rimborso delle cure dentistiche.",
                    action: "Inviare la fattura entro la scadenza", categorie: .sante),
                AdminDocument(id: 2, type: "Bolletta", organisme: "Enel",
                    titre: "Bolletta elettrica — giugno", urgence: .vert,
                    explication: "La bolletta è disponibile. L'addebito avverrà automaticamente in banca.",
                    action: "Conservare per il proprio archivio", categorie: .energie),
                AdminDocument(id: 3, type: "Avviso", organisme: "Agenzia delle Entrate",
                    titre: "Avviso IMU", urgence: .rouge,
                    dateLimite: "10 giugno 2026",
                    explication: "Deve pagare l'imposta sulla casa entro la data indicata.",
                    action: "Pagare online o con modello F24", categorie: .impots),
            ]
        case .pt:
            return [
                AdminDocument(id: 1, type: "Carta", organisme: "SNS",
                    titre: "Reembolso de tratamento dentário", urgence: .orange,
                    dateLimite: "15 de junho de 2026",
                    explication: "O SNS precisa da sua fatura para concluir o reembolso do tratamento dentário.",
                    action: "Enviar a fatura antes do prazo", categorie: .sante),
                AdminDocument(id: 2, type: "Fatura", organisme: "EDP",
                    titre: "Fatura de eletricidade — junho", urgence: .vert,
                    explication: "A sua fatura está disponível. O pagamento será feito automaticamente por débito direto.",
                    action: "Guardar para o seu arquivo", categorie: .energie),
                AdminDocument(id: 3, type: "Aviso", organisme: "Autoridade Tributária",
                    titre: "Aviso de IMI", urgence: .rouge,
                    dateLimite: "10 de junho de 2026",
                    explication: "Tem de pagar o imposto sobre o imóvel antes da data indicada.",
                    action: "Pagar online ou no banco", categorie: .impots),
            ]
        }
    }
}
