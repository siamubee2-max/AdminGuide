import SwiftUI

struct DashboardView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: InkTheme.Spacing.md) {
                statCard(title: "Documents", value: "\(environment.documents.documents.count)", symbol: "doc.fill", action: openDocuments)
                statCard(title: "Urgents", value: "\(environment.documents.urgentCount)", symbol: "exclamationmark.triangle.fill", tint: Color(hex: 0xDC2626), action: openDocuments)
                statCard(title: "Cette semaine", value: "\(environment.documents.documents.filter { $0.urgence == .orange }.count)", symbol: "clock.fill", tint: Color(hex: 0xD97706), action: openDocuments)
                if let remaining = environment.usage.scansRemaining(tier: environment.premium.tier) {
                    statCard(title: "Scans restants", value: "\(remaining)", symbol: "camera.fill", action: { environment.router.present(.premium) })
                }
            }
            .padding(InkTheme.Spacing.lg)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("dashboard.title"))
    }

    private func openDocuments() {
        environment.router.selectedTab = .documents
        environment.router.dismissSheet()
    }

    private func statCard(title: String, value: String, symbol: String, tint: Color = InkTheme.Colors.accent, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: InkTheme.Spacing.md) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                    .foregroundStyle(tint)
                    .frame(width: 52, height: 52)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                    Text(value)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(InkTheme.Colors.tertiaryText)
            }
            .padding(InkTheme.Spacing.lg)
            .inkCard()
        }
        .buttonStyle(.plain)
    }
}
