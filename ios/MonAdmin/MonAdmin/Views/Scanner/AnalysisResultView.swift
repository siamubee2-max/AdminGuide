import SwiftUI

struct AnalysisResultView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let result: AIService.AnalysisResult
    let imagePath: String?

    @State private var generatedResponse: AIService.GeneratedResponse?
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
            contenuBrut: result.contenuBrut
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L99Theme.Spacing.lg) {
                headerSection
                if result.montant != nil || result.dateLimite != nil { metaSection }
                section(L10n.t("result.explain"), result.explication, "text.book.closed.fill")
                section(L10n.t("result.action"), result.action, "checkmark.circle.fill")
                if let gen = generatedResponse {
                    section("Réponse proposée",
                            "\(gen.objet)\n\n\(gen.corps)\n\n\(gen.signature)",
                            "envelope.fill")
                }
                saveButton
                secondaryActions
            }
            .padding(L99Theme.Spacing.lg)
        }
        .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
        .navigationTitle("Résultat")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showTemplates) {
            ResponseTemplatesView(document: savedDocument ?? tempDocument)
                .environment(environment)
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: L99Theme.Spacing.sm) {
            UrgenceBadge(level: result.urgence)
            Text(result.titre)
                .font(.system(size: 28, weight: .bold, design: .rounded))
            Label(result.organisme, systemImage: "building.2")
                .l99Body(17)
                .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))
        }
    }

    @ViewBuilder
    private var metaSection: some View {
        HStack(spacing: L99Theme.Spacing.md) {
            if let montant = result.montant {
                metaChip(montant, "eurosign.circle.fill", Color(hex: 0xD97706))
            }
            if let date = result.dateLimite {
                metaChip(date, "calendar.badge.exclamationmark", L99Theme.Colors.destructive)
            }
        }
    }

    private func metaChip(_ value: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(value).font(.system(size: 15, weight: .semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .l99GlassCard(cornerRadius: 16, tint: color.opacity(0.1))
    }

    private func section(_ title: String, _ body: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).l99Label(18)
            Text(body).l99Body(18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(L99Theme.Spacing.lg)
        .l99GlassCard()
    }

    private var saveButton: some View {
        L99PrimaryButton(
            title: savedDocument != nil ? "Enregistré ✓" : L10n.t("result.save"),
            systemImage: savedDocument != nil ? "checkmark.circle.fill" : "square.and.arrow.down.fill",
            tint: savedDocument != nil ? L99Theme.Colors.accent : L99Theme.Colors.primary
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
        VStack(spacing: L99Theme.Spacing.sm) {
            Button {
                Task { await generateReply() }
            } label: {
                Group {
                    if isGenerating {
                        ProgressView()
                    } else {
                        Label("Générer une réponse IA", systemImage: "envelope.badge.fill")
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
            .tint(L99Theme.Colors.primary)
            .disabled(isGenerating)

            Button { showTemplates = true } label: {
                Label("Modèles de réponse", systemImage: "pencil.and.list.clipboard")
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
            .tint(L99Theme.Colors.primary)
        }
    }

    private func generateReply() async {
        isGenerating = true
        defer { isGenerating = false }
        generatedResponse = try? await AIService.shared.generateResponse(
            document: tempDocument,
            user: environment.settings.profile,
            language: environment.settings.language
        )
    }
}
