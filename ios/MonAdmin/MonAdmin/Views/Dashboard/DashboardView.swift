import SwiftUI

struct DashboardView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: InkTheme.Spacing.md) {
                statCard(title: L10n.t("docs.title", language: environment.settings.language), value: "\(environment.documents.documents.count)", symbol: "doc.fill", action: openDocuments)
                statCard(title: L10n.t("dashboard.urgent", language: environment.settings.language), value: "\(environment.documents.urgentCount)", symbol: "exclamationmark.triangle.fill", tint: Color(hex: 0xDC2626), action: openDocuments)
                statCard(title: L10n.t("dashboard.this_week", language: environment.settings.language), value: "\(environment.documents.documents.filter { $0.urgence == .orange }.count)", symbol: "clock.fill", tint: Color(hex: 0xD97706), action: openDocuments)
                if let remaining = environment.usage.scansRemaining(tier: environment.premium.tier) {
                    statCard(title: L10n.t("dashboard.scans_remaining", language: environment.settings.language), value: "\(remaining)", symbol: "camera.fill", action: { environment.router.present(.premium) })
                }
            }
            .padding(InkTheme.Spacing.lg)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("dashboard.title", language: environment.settings.language))
    }

    private func openDocuments() {
        environment.router.selectedTab = .documents
        environment.router.dismissSheet()
    }

    private func statCard(title: String, value: String, symbol: String, tint: Color = InkTheme.Colors.accent, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: InkTheme.Spacing.md) {
                Image(systemName: symbol)
                    .appFont(22)
                    .foregroundStyle(tint)
                    .frame(width: 52, height: 52)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .appFont(15, weight: .medium)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                    Text(value)
                        .appFont(32, weight: .bold)
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .appFont(18, weight: .semibold)
                    .foregroundStyle(InkTheme.Colors.tertiaryText)
            }
            .padding(InkTheme.Spacing.lg)
            .inkCard()
        }
        .buttonStyle(.plain)
    }
}
