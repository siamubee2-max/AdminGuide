import SwiftUI

struct AnalysisResultView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let result: AIService.AnalysisResult
    let imagePath: String?

    @State private var generatedResponse: AIService.GeneratedResponse?
    @State private var generationFailed = false
    @State private var isGenerating = false
    @State private var showTemplates = false
    @State private var savedDocument: AdminDocument?

    private var tempDocument: AdminDocument {
        AdminDocument(
            type: result.type,
            organisme: result.organisme,
            titre: result.titre,
            urgence: result.urgence,
            urgenceLabel: result.urgenceLabel,
            montant: result.montant,
            dateLimite: result.dateLimite,
            explication: result.explication,
            action: result.action,
            categorie: result.categorie,
            contenuBrut: result.contenuBrut,
            actions: result.actions,
            riskSignals: result.riskSignals,
            scamRisk: result.scamRisk,
            familySummary: result.familySummary
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InkTheme.Spacing.lg) {
                headerSection
                if let level = result.scamRisk {
                    RiskBanner(level: level, signals: result.riskSignals ?? [])
                }
                if result.montant != nil || result.dateLimite != nil { metaSection }
                section(L10n.t("result.explain", language: environment.settings.language), result.explication, "text.book.closed.fill")
                section(L10n.t("result.action", language: environment.settings.language), result.action, "checkmark.circle.fill")
                if let actions = result.actions, !actions.isEmpty {
                    ActionsCard(actions: actions)
                }
                if let summary = result.familySummary, !summary.isEmpty {
                    FamilySummaryCard(summary: summary)
                }
                if let gen = generatedResponse {
                    section(L10n.t("result.proposed", language: environment.settings.language),
                            "\(gen.objet)\n\n\(gen.corps)\n\n\(gen.signature)",
                            "envelope.fill")
                }
                saveButton
                secondaryActions
            }
            .padding(InkTheme.Spacing.lg)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("result.screen_title", language: environment.settings.language))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showTemplates) {
            ResponseTemplatesView(document: savedDocument ?? tempDocument)
                .environment(environment)
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: InkTheme.Spacing.sm) {
            UrgenceBadge(level: result.urgence)
            Text(result.titre)
                .appFont(27, weight: .bold, relativeTo: .title)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .accessibilityAddTraits(.isHeader)
            Label(result.organisme, systemImage: "building.2")
                .appFont(16)
                .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
        }
    }

    @ViewBuilder
    private var metaSection: some View {
        HStack(spacing: InkTheme.Spacing.md) {
            if let montant = result.montant {
                metaChip(montant, "eurosign.circle.fill", InkTheme.Colors.warning(colorScheme))
            }
            if let date = result.dateLimite {
                metaChip(date, "calendar.badge.exclamationmark", InkTheme.Colors.danger(colorScheme))
            }
        }
    }

    private func metaChip(_ value: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(value).appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
    }

    private func section(_ title: String, _ body: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .appFont(17, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            Text(body)
                .appFont(18)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(InkTheme.Spacing.lg)
        .inkCard()
    }

    private var saveButton: some View {
        InkPrimaryButton(
            title: savedDocument != nil ? "\(L10n.t("result.saved", language: environment.settings.language)) ✓" : L10n.t("result.save", language: environment.settings.language),
            leadingSystemImage: savedDocument != nil ? "checkmark.circle.fill" : "square.and.arrow.down.fill",
            trailingSystemImage: nil
        ) {
            if savedDocument == nil {
                let doc = environment.documents.addFromAnalysis(result, imagePath: imagePath, history: environment.history)
                savedDocument = doc
            } else {
                dismiss()
            }
        }
    }

    private var secondaryActions: some View {
        VStack(spacing: InkTheme.Spacing.sm) {
            if generationFailed {
                Text(L10n.t("result.generate_error", language: environment.settings.language))
                    .appFont(15)
                    .foregroundStyle(InkTheme.Colors.danger(colorScheme))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                Task { await generateReply() }
            } label: {
                Group {
                    if isGenerating {
                        ProgressView()
                    } else {
                        Label(L10n.t("result.generate_ai", language: environment.settings.language), systemImage: "envelope.badge.fill")
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
            .tint(InkTheme.Colors.borderedTint(InkTheme.Colors.accent, on: colorScheme))
            .disabled(isGenerating)

            Button { showTemplates = true } label: {
                Label(L10n.t("result.templates", language: environment.settings.language), systemImage: "pencil.and.list.clipboard")
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
            .tint(InkTheme.Colors.borderedTint(InkTheme.Colors.accent, on: colorScheme))
        }
    }

    private func generateReply() async {
        isGenerating = true
        generationFailed = false
        defer { isGenerating = false }
        do {
            generatedResponse = try await AIService.shared.generateResponse(
                document: tempDocument,
                user: environment.settings.profile,
                language: environment.settings.language
            )
        } catch {
            generationFailed = true
        }
    }
}
