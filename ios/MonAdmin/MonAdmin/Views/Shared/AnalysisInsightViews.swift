import SwiftUI

/// Bandeau « signaux de risque ». Ce n'est jamais un verdict : il invite à
/// vérifier. Le niveau est porté par une icône et un texte, pas par la seule
/// couleur. Rien ne s'affiche quand le niveau est `.aucun`.
struct RiskBanner: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    let level: ScamRiskLevel
    let signals: [String]

    private var language: AppLanguage { environment.settings.language }
    private var isHigh: Bool { level == .eleve }
    private var tint: Color {
        isHigh ? InkTheme.Colors.danger(colorScheme) : InkTheme.Colors.warning(colorScheme)
    }

    var body: some View {
        if level != .aucun {
            VStack(alignment: .leading, spacing: 10) {
                // Titre en couleur de texte principale : la teinte d'alerte seule
                // n'atteint pas le contraste AA sur le fond du bandeau (surtout
                // l'orange en mode clair). L'icône garde la teinte ; le sens est
                // porté par le texte.
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: isHigh ? "exclamationmark.shield.fill" : "shield.lefthalf.filled")
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                    Text(L10n.t(isHigh ? "risk.high.title" : "risk.check.title", language: language))
                        .appFont(19, weight: .bold, relativeTo: .headline)
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Text(L10n.t(isHigh ? "risk.high.advice" : "risk.check.advice", language: language))
                    .appFont(17)
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                ForEach(Array(signals.enumerated()), id: \.offset) { _, signal in
                    Label(signal, systemImage: "exclamationmark.circle")
                        .appFont(16)
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                }
                // Couleur principale, pas « secondaire » : le gris secondaire est
                // sous 4,5:1 sur le fond teinté du bandeau en mode clair.
                Text(L10n.t("risk.footer", language: language))
                    .appFont(15)
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(InkTheme.Spacing.lg)
            .background(tint.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous)
                .stroke(tint, lineWidth: 2))
            .accessibilityElement(children: .contain)
        }
    }
}

/// Actions proposées, la plus utile en premier (mise en avant par le poids de police).
struct ActionsCard: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    let actions: [DocumentAction]

    private var language: AppLanguage { environment.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(L10n.t("result.actions_title", language: language), systemImage: "list.bullet.clipboard.fill")
                .appFont(17, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(actions.enumerated()), id: \.offset) { index, action in
                Label(action.localizedLabel(language), systemImage: action.symbolName)
                    .appFont(18, weight: index == 0 ? .semibold : .regular)
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(InkTheme.Spacing.lg)
        .inkCard()
    }
}

/// Résumé à transmettre à un proche. L'envoi passe par la feuille de partage du
/// système : la personne choisit elle-même le destinataire et le canal.
struct FamilySummaryCard: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    let summary: String

    private var language: AppLanguage { environment.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(L10n.t("result.family_summary_title", language: language), systemImage: "person.2.fill")
                .appFont(17, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .accessibilityAddTraits(.isHeader)
            Text(summary)
                .appFont(18)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .lineSpacing(2)
            ShareLink(item: summary) {
                Label(L10n.t("result.family_summary_share", language: language), systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
            .tint(InkTheme.Colors.borderedTint(InkTheme.Colors.accent, on: colorScheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(InkTheme.Spacing.lg)
        .inkCard()
    }
}
