import SwiftUI

struct ResponseTemplatesView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let document: AdminDocument

    @State private var selected: ResponseTemplate?
    @State private var showPreview = false
    @State private var copied = false

    private var templates: [ResponseTemplate] {
        AIService.shared.generateTemplates(
            for: document,
            user: environment.settings.profile,
            language: environment.settings.language
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: L99Theme.Spacing.lg) {
                    Text("Choisissez un modèle adapté à votre situation")
                        .l99Body(17)
                        .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))

                    ForEach(templates) { template in
                        Button { selected = template; showPreview = true } label: {
                            templateRow(template)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(L99Theme.Spacing.lg)
            }
            .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
            .navigationTitle("Modèles de réponse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .sheet(item: $selected) { template in
                templatePreview(template)
            }
        }
    }

    private func templateRow(_ template: ResponseTemplate) -> some View {
        HStack(spacing: L99Theme.Spacing.md) {
            Image(systemName: template.symbolName)
                .font(.title2)
                .frame(width: 48, height: 48)
                .foregroundStyle(tint(for: template.type))
            VStack(alignment: .leading, spacing: 4) {
                Text(template.label).l99Label(17)
                Text(template.description)
                    .font(.system(size: 15))
                    .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))
        }
        .padding(L99Theme.Spacing.md)
        .frame(minHeight: 72)
        .l99GlassCard(tint: tint(for: template.type).opacity(0.08), interactive: true)
    }

    @ViewBuilder
    private func templatePreview(_ template: ResponseTemplate) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: L99Theme.Spacing.lg) {
                    HStack {
                        Image(systemName: template.symbolName)
                            .font(.title)
                            .foregroundStyle(tint(for: template.type))
                        VStack(alignment: .leading) {
                            Text(template.label).l99Label(20)
                            Text(template.description)
                                .font(.subheadline)
                                .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))
                        }
                    }

                    infoSection("OBJET", template.subject)
                    infoSection("CONTENU", template.body)

                    HStack(spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(.yellow)
                        Text("Personnalisez les parties entre crochets [ ] avant d'envoyer.")
                            .font(.system(size: 15))
                            .foregroundStyle(Color(hex: 0x1E40AF))
                    }
                    .padding(L99Theme.Spacing.md)
                    .l99GlassCard(tint: Color(hex: 0xBFDBFE).opacity(0.4))

                    L99PrimaryButton(
                        title: copied ? "Copié !" : "Copier la réponse",
                        systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc.fill",
                        tint: copied ? L99Theme.Colors.accent : L99Theme.Colors.primary
                    ) {
                        UIPasteboard.general.string = "Objet : \(template.subject)\n\n\(template.body)"
                        copied = true
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            copied = false
                        }
                    }
                }
                .padding(L99Theme.Spacing.lg)
            }
            .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
            .navigationTitle(template.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Retour") { selected = nil }
                }
            }
        }
    }

    private func infoSection(_ title: String, _ content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))
            Text(content).l99Body(17)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(L99Theme.Spacing.lg)
        .l99GlassCard()
    }

    private func tint(for type: ResponseTemplate.TemplateType) -> Color {
        switch type {
        case .accept: L99Theme.Colors.accent
        case .refuse: L99Theme.Colors.destructive
        case .infoRequest: L99Theme.Colors.primary
        case .confirm: Color.purple
        case .delay: Color(hex: 0xD97706)
        case .complaint: L99Theme.Colors.destructive
        }
    }
}
