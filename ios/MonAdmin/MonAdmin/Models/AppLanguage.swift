import Foundation

enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case fr
    case en
    case es
    case de
    case it
    case pt

    var displayName: String {
        switch self {
        case .fr: "Français"
        case .en: "English"
        case .es: "Español"
        case .de: "Deutsch"
        case .it: "Italiano"
        case .pt: "Português"
        }
    }

    /// English name of the language, for instructing a model which language to
    /// answer in (e.g. "Respond in German").
    var englishName: String {
        switch self {
        case .fr: "French"
        case .en: "English"
        case .es: "Spanish"
        case .de: "German"
        case .it: "Italian"
        case .pt: "Portuguese"
        }
    }

    /// Well-known issuing bodies (administrations + utilities) of each
    /// language's primary market. Used ONLY as examples to steer document
    /// analysis toward the right `organisme` — the analyzer still extracts
    /// whatever organisation actually appears on the document.
    ///
    /// Note: this maps language → primary country (fr→France, en→UK, …); a
    /// French speaker in Belgium will still get extraction, just French-market
    /// hints. Refine per-region if/when the app targets secondary markets.
    var commonOrganismes: String {
        switch self {
        case .fr: "CPAM, Ameli, CAF, Impôts/DGFIP, URSSAF, France Travail, EDF, Engie"
        case .en: "HMRC, NHS, DWP, Council Tax, DVLA, TV Licensing, British Gas"
        case .es: "Seguridad Social, Agencia Tributaria (Hacienda), DGT, INSS, Iberdrola, Endesa"
        case .de: "Finanzamt, Krankenkasse (AOK/TK), Deutsche Rentenversicherung, Bundesagentur für Arbeit, Rundfunkbeitrag, E.ON"
        case .it: "Agenzia delle Entrate, INPS, ASL, INAIL, Comune (IMU/TARI), Enel, Acea"
        case .pt: "Segurança Social, Autoridade Tributária (Finanças), SNS, ADSE, EDP, Galp"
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
