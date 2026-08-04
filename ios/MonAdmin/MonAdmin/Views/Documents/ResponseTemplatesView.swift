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
                VStack(alignment: .leading, spacing: InkTheme.Spacing.lg) {
                    Text(L10n.t("templates.choose", language: environment.settings.language))
                        .appFont(17)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))

                    ForEach(templates) { template in
                        Button { selected = template; showPreview = true } label: {
                            templateRow(template)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(InkTheme.Spacing.lg)
            }
            .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
            .navigationTitle(L10n.t("result.templates", language: environment.settings.language))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("common.close", language: environment.settings.language)) { dismiss() }
                }
            }
            .sheet(item: $selected) { template in
                templatePreview(template)
            }
        }
    }

    private func templateRow(_ template: ResponseTemplate) -> some View {
        HStack(spacing: InkTheme.Spacing.md) {
            Image(systemName: template.symbolName)
                .appFont(20)
                .foregroundStyle(tint(for: template.type))
                .frame(width: 46, height: 46)
                .background(tint(for: template.type).opacity(0.12), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(template.label)
                    .appFont(17, weight: .semibold)
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                Text(template.description)
                    .appFont(15)
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
            }
            Spacer()
            Image(systemName: "chevron.right")
                .appFont(18, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.tertiaryText)
        }
        .padding(InkTheme.Spacing.md)
        .frame(minHeight: 72)
        .inkCard()
    }

    @ViewBuilder
    private func templatePreview(_ template: ResponseTemplate) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: InkTheme.Spacing.lg) {
                    HStack {
                        Image(systemName: template.symbolName)
                            .font(.title)
                            .foregroundStyle(tint(for: template.type))
                        VStack(alignment: .leading) {
                            Text(template.label)
                                .appFont(20, weight: .semibold)
                                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                            Text(template.description)
                                .font(.subheadline)
                                .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                        }
                    }

                    infoSection(L10n.t("templates.subject", language: environment.settings.language), template.subject)
                    infoSection(L10n.t("templates.content", language: environment.settings.language), template.body)

                    HStack(spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(InkTheme.Colors.accent)
                        Text(L10n.t("templates.customize", language: environment.settings.language))
                            .appFont(15)
                            .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    }
                    .padding(InkTheme.Spacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(InkTheme.Colors.accentTint, in: RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous))

                    InkPrimaryButton(
                        title: copied ? L10n.t("templates.copied", language: environment.settings.language) : L10n.t("templates.copy", language: environment.settings.language),
                        leadingSystemImage: copied ? "checkmark.circle.fill" : "doc.on.doc.fill",
                        trailingSystemImage: nil
                    ) {
                        UIPasteboard.general.string = "\(L10n.t("templates.subject", language: environment.settings.language)) : \(template.subject)\n\n\(template.body)"
                        copied = true
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            copied = false
                        }
                    }
                }
                .padding(InkTheme.Spacing.lg)
            }
            .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
            .navigationTitle(template.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("common.back", language: environment.settings.language)) { selected = nil }
                }
            }
        }
    }

    private func infoSection(_ title: String, _ content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .appFont(12, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
            Text(content)
                .appFont(17)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(InkTheme.Spacing.lg)
        .inkCard()
    }

    private func tint(for type: ResponseTemplate.TemplateType) -> Color {
        switch type {
        case .accept: Color(hex: 0x059669)
        case .refuse: Color(hex: 0xDC2626)
        case .infoRequest: InkTheme.Colors.accent
        case .confirm: Color.purple
        case .delay: Color(hex: 0xD97706)
        case .complaint: Color(hex: 0xDC2626)
        }
    }
}
