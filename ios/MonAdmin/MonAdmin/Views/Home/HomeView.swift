import SwiftUI

struct HomeView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    private var lang: AppLanguage { environment.settings.language }

    private var greetingKey: String {
        let hour = Calendar.current.component(.hour, from: .now)
        if hour < 12 { return "home.greeting_morning" }
        if hour < 18 { return "home.greeting_afternoon" }
        return "home.greeting_evening"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: L99Theme.Spacing.lg) {
                    header
                    if !environment.documents.documents.isEmpty { mailAlertCard }
                    scanButton
                    quickActions
                }
                .padding(.horizontal, L99Theme.Spacing.lg)
                .padding(.bottom, L99Theme.Spacing.xl)
            }
            .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { environment.router.present(.settings) } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel(L10n.t("settings.title", language: lang))
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t(greetingKey, language: lang))
                    .l99Title(28)
                Text("\(environment.settings.profile.prenom) !")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(L99Theme.Colors.primary)
                Text(L10n.t("home.subtitle", language: lang))
                    .l99Body(18)
                    .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))
            }
            Spacer()
            Image(systemName: environment.settings.profile.avatarSymbol)
                .font(.system(size: 44))
                .foregroundStyle(L99Theme.Colors.primary)
                .frame(width: 80, height: 80)
                .l99GlassCard(cornerRadius: 40, tint: L99Theme.Colors.primary.opacity(0.2))
        }
        .padding(.top, L99Theme.Spacing.md)
    }

    private var mailAlertCard: some View {
        let pending = environment.documents.documents.count
        let urgent = environment.documents.urgentCount
        return Button { environment.router.present(.dashboard) } label: {
            HStack {
                Image(systemName: urgent > 0 ? "bolt.fill" : "tray.full.fill")
                    .font(.title2)
                    .foregroundStyle(urgent > 0 ? Color(hex: 0xD97706) : L99Theme.Colors.primary)
                VStack(alignment: .leading) {
                    Text("\(pending) courrier\(pending > 1 ? "s" : "")")
                        .l99Label(18)
                    if urgent > 0 {
                        Text("\(urgent) urgent\(urgent > 1 ? "s" : "")")
                            .foregroundStyle(L99Theme.Colors.destructive)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
            }
            .padding(L99Theme.Spacing.lg)
        }
        .buttonStyle(.plain)
        .l99GlassCard(tint: L99Theme.Colors.primary.opacity(0.1), interactive: true)
    }

    private var scanButton: some View {
        L99PrimaryButton(
            title: L10n.t("home.scan", language: lang),
            subtitle: L10n.t("home.scan_sub", language: lang),
            systemImage: "camera.fill"
        ) {
            guard environment.usage.canScan(tier: environment.premium.tier) else {
                environment.router.present(.premium)
                return
            }
            _ = environment.premium.requirePremium(router: environment.router)
        }
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: L99Theme.Spacing.md) {
            Text(L10n.t("home.quick", language: lang)).l99Label(20)
            quickRow(symbol: "mic.fill", title: L10n.t("home.voice", language: lang)) {
                environment.router.present(.vocal)
            }
            quickRow(symbol: "person.2.fill", title: L10n.t("home.family", language: lang)) {
                if environment.premium.tier.isFamily {
                    environment.router.present(.family)
                } else {
                    environment.router.present(.premium)
                }
            }
            quickRow(symbol: "clock.fill", title: L10n.t("home.history", language: lang)) {
                environment.router.present(.history)
            }
            quickRow(symbol: "chart.bar.fill", title: L10n.t("home.dashboard", language: lang)) {
                environment.router.present(.dashboard)
            }
        }
    }

    private func quickRow(symbol: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: symbol)
                    .frame(width: 48, height: 48)
                    .foregroundStyle(L99Theme.Colors.primary)
                Text(title).l99Label(17)
                Spacer()
                Image(systemName: "chevron.right")
            }
            .padding(L99Theme.Spacing.md)
            .frame(minHeight: 64)
        }
        .buttonStyle(.plain)
        .l99GlassCard(interactive: true)
    }
}
