package store.inferencevision.monadmin.model

/**
 * Market-appropriate demo documents shown to a brand-new user before their first
 * scan — a health reimbursement (orange), an electricity bill (vert) and a
 * property-tax notice (rouge), localised per market. Mirrors
 * `AdminDocument.samples(for:)` (iOS).
 */
object DocumentSamples {
    fun samples(language: AppLanguage): List<AdminDocument> = when (language) {
        AppLanguage.FR -> listOf(
            AdminDocument.make(1, "Courrier", "CPAM", "Remboursement soins dentaires", UrgenceLevel.ORANGE,
                dateLimite = "15 juin 2026",
                explication = "La CPAM vous demande d'envoyer une facture pour finaliser votre remboursement.",
                action = "Envoyer la facture avant la date limite", categorie = DocumentCategory.SANTE),
            AdminDocument.make(2, "Facture", "EDF", "Facture électricité — juin", UrgenceLevel.VERT,
                explication = "Votre facture est disponible. Le prélèvement aura lieu automatiquement.",
                action = "Conserver pour vos archives", categorie = DocumentCategory.ENERGIE),
            AdminDocument.make(3, "Avis", "Impôts", "Avis de taxe foncière", UrgenceLevel.ROUGE,
                dateLimite = "10 juin 2026",
                explication = "Vous devez régler votre taxe foncière avant la date indiquée.",
                action = "Payer en ligne ou par chèque", categorie = DocumentCategory.IMPOTS),
        )
        AppLanguage.EN -> listOf(
            AdminDocument.make(1, "Letter", "NHS", "Dental treatment refund", UrgenceLevel.ORANGE,
                dateLimite = "15 June 2026",
                explication = "The NHS needs your receipt to finish processing your dental refund.",
                action = "Send the receipt before the deadline", categorie = DocumentCategory.SANTE),
            AdminDocument.make(2, "Bill", "British Gas", "Electricity bill — June", UrgenceLevel.VERT,
                explication = "Your bill is ready. Payment will be taken automatically by direct debit.",
                action = "Keep it for your records", categorie = DocumentCategory.ENERGIE),
            AdminDocument.make(3, "Notice", "Council Tax", "Council Tax bill", UrgenceLevel.ROUGE,
                dateLimite = "10 June 2026",
                explication = "You need to pay your Council Tax before the date shown.",
                action = "Pay online or by cheque", categorie = DocumentCategory.IMPOTS),
        )
        AppLanguage.ES -> listOf(
            AdminDocument.make(1, "Carta", "Seguridad Social", "Reembolso de tratamiento dental", UrgenceLevel.ORANGE,
                dateLimite = "15 de junio de 2026",
                explication = "La Seguridad Social necesita su factura para tramitar el reembolso dental.",
                action = "Enviar la factura antes de la fecha límite", categorie = DocumentCategory.SANTE),
            AdminDocument.make(2, "Factura", "Iberdrola", "Factura de electricidad — junio", UrgenceLevel.VERT,
                explication = "Su factura está disponible. El cobro se hará automáticamente por domiciliación.",
                action = "Guardar para su archivo", categorie = DocumentCategory.ENERGIE),
            AdminDocument.make(3, "Aviso", "Agencia Tributaria", "Aviso de IBI", UrgenceLevel.ROUGE,
                dateLimite = "10 de junio de 2026",
                explication = "Debe pagar el impuesto sobre bienes inmuebles antes de la fecha indicada.",
                action = "Pagar por internet o en el banco", categorie = DocumentCategory.IMPOTS),
        )
        AppLanguage.DE -> listOf(
            AdminDocument.make(1, "Brief", "AOK", "Erstattung Zahnbehandlung", UrgenceLevel.ORANGE,
                dateLimite = "15. Juni 2026",
                explication = "Die Krankenkasse benötigt Ihre Rechnung, um die Erstattung abzuschließen.",
                action = "Rechnung vor dem Stichtag einsenden", categorie = DocumentCategory.SANTE),
            AdminDocument.make(2, "Rechnung", "E.ON", "Stromrechnung — Juni", UrgenceLevel.VERT,
                explication = "Ihre Rechnung liegt vor. Der Betrag wird automatisch per Lastschrift abgebucht.",
                action = "Für Ihre Unterlagen aufbewahren", categorie = DocumentCategory.ENERGIE),
            AdminDocument.make(3, "Bescheid", "Finanzamt", "Grundsteuerbescheid", UrgenceLevel.ROUGE,
                dateLimite = "10. Juni 2026",
                explication = "Sie müssen die Grundsteuer bis zum angegebenen Datum bezahlen.",
                action = "Online oder per Überweisung zahlen", categorie = DocumentCategory.IMPOTS),
        )
        AppLanguage.IT -> listOf(
            AdminDocument.make(1, "Lettera", "ASL", "Rimborso cure dentistiche", UrgenceLevel.ORANGE,
                dateLimite = "15 giugno 2026",
                explication = "L'ASL ha bisogno della fattura per completare il rimborso delle cure dentistiche.",
                action = "Inviare la fattura entro la scadenza", categorie = DocumentCategory.SANTE),
            AdminDocument.make(2, "Bolletta", "Enel", "Bolletta elettrica — giugno", UrgenceLevel.VERT,
                explication = "La bolletta è disponibile. L'addebito avverrà automaticamente in banca.",
                action = "Conservare per il proprio archivio", categorie = DocumentCategory.ENERGIE),
            AdminDocument.make(3, "Avviso", "Agenzia delle Entrate", "Avviso IMU", UrgenceLevel.ROUGE,
                dateLimite = "10 giugno 2026",
                explication = "Deve pagare l'imposta sulla casa entro la data indicata.",
                action = "Pagare online o con modello F24", categorie = DocumentCategory.IMPOTS),
        )
        AppLanguage.PT -> listOf(
            AdminDocument.make(1, "Carta", "SNS", "Reembolso de tratamento dentário", UrgenceLevel.ORANGE,
                dateLimite = "15 de junho de 2026",
                explication = "O SNS precisa da sua fatura para concluir o reembolso do tratamento dentário.",
                action = "Enviar a fatura antes do prazo", categorie = DocumentCategory.SANTE),
            AdminDocument.make(2, "Fatura", "EDP", "Fatura de eletricidade — junho", UrgenceLevel.VERT,
                explication = "A sua fatura está disponível. O pagamento será feito automaticamente por débito direto.",
                action = "Guardar para o seu arquivo", categorie = DocumentCategory.ENERGIE),
            AdminDocument.make(3, "Aviso", "Autoridade Tributária", "Aviso de IMI", UrgenceLevel.ROUGE,
                dateLimite = "10 de junho de 2026",
                explication = "Tem de pagar o imposto sobre o imóvel antes da data indicada.",
                action = "Pagar online ou no banco", categorie = DocumentCategory.IMPOTS),
        )
    }
}
