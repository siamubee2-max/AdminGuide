import SwiftUI

struct DashboardView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: L99Theme.Spacing.lg) {
                statCard(title: "Documents", value: "\(environment.documents.documents.count)", symbol: "doc.fill")
                statCard(title: "Urgents", value: "\(environment.documents.urgentCount)", symbol: "exclamationmark.triangle.fill", tint: L99Theme.Colors.destructive)
                statCard(title: "Cette semaine", value: "\(environment.documents.documents.filter { $0.urgence == .orange }.count)", symbol: "clock.fill", tint: Color(hex: 0xD97706))
                if let remaining = environment.usage.scansRemaining(tier: environment.premium.tier) {
                    statCard(title: "Scans restants", value: "\(remaining)", symbol: "camera.fill")
                }
            }
            .padding(L99Theme.Spacing.lg)
        }
        .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("dashboard.title"))
    }

    private func statCard(title: String, value: String, symbol: String, tint: Color = L99Theme.Colors.primary) -> some View {
        HStack {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(tint)
                .frame(width: 56)
            VStack(alignment: .leading) {
                Text(title).l99Label(16)
                Text(value)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
            }
            Spacer()
        }
        .padding(L99Theme.Spacing.lg)
        .l99GlassCard(tint: tint.opacity(0.1))
    }
}
