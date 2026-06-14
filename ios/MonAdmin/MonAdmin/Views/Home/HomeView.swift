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
                VStack(alignment: .leading, spacing: InkTheme.Spacing.lg) {
                    header
                    if !environment.documents.documents.isEmpty { mailAlertCard }
                    scanButton
                    quickActions
                }
                .padding(.horizontal, InkTheme.Spacing.lg)
                .padding(.bottom, InkTheme.Spacing.xl)
            }
            .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { environment.router.present(.settings) } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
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
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                Text("\(environment.settings.profile.prenom) !")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                Text(L10n.t("home.subtitle", language: lang))
                    .font(.system(size: 16))
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
            }
            Spacer()
            Button { environment.router.present(.settings) } label: {
                Image(systemName: environment.settings.profile.avatarSymbol)
                    .font(.system(size: 34))
                    .foregroundStyle(InkTheme.Colors.accent)
                    .frame(width: 64, height: 64)
                    .background(InkTheme.Colors.accentTint, in: RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mon profil")
        }
        .padding(.top, InkTheme.Spacing.md)
    }

    private var mailAlertCard: some View {
        let pending = environment.documents.documents.count
        let urgent = environment.documents.urgentCount
        return Button { environment.router.present(.dashboard) } label: {
            HStack(spacing: InkTheme.Spacing.md) {
                Image(systemName: urgent > 0 ? "exclamationmark.triangle.fill" : "tray.full.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(urgent > 0 ? Color(hex: 0xD97706) : InkTheme.Colors.accent)
                    .frame(width: 46, height: 46)
                    .background(
                        (urgent > 0 ? Color(hex: 0xD97706).opacity(0.12) : InkTheme.Colors.accentTint),
                        in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(pending) courrier\(pending > 1 ? "s" : "")")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    if urgent > 0 {
                        Text("\(urgent) urgent\(urgent > 1 ? "s" : "")")
                            .font(.system(size: 14))
                            .foregroundStyle(Color(hex: 0xDC2626))
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(InkTheme.Colors.tertiaryText)
            }
            .padding(InkTheme.Spacing.md)
            .frame(minHeight: 72)
            .inkCard()
        }
        .buttonStyle(.plain)
    }

    private var scanButton: some View {
        Button {
            guard environment.usage.canScan(tier: environment.premium.tier) else {
                environment.router.present(.premium)
                return
            }
            _ = environment.premium.requirePremium(router: environment.router)
        } label: {
            HStack(spacing: InkTheme.Spacing.md) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(InkTheme.Colors.paper(colorScheme))
                    .frame(width: 54, height: 54)
                    .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("home.scan", language: lang))
                        .font(.system(size: 19, weight: .semibold))
                    Text(L10n.t("home.scan_sub", language: lang))
                        .font(.system(size: 14))
                        .opacity(0.7)
                }
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: .semibold))
            }
            .foregroundStyle(InkTheme.Colors.paper(colorScheme))
            .padding(InkTheme.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                InkTheme.Colors.foreground(colorScheme),
                in: RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: InkTheme.Spacing.md) {
            Text(L10n.t("home.quick", language: lang))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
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
            HStack(spacing: InkTheme.Spacing.md) {
                Image(systemName: symbol)
                    .font(.system(size: 20))
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    .frame(width: 44, height: 44)
                    .background(InkTheme.Colors.tile(colorScheme), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
                Text(title)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(InkTheme.Colors.tertiaryText)
            }
            .padding(InkTheme.Spacing.md)
            .frame(minHeight: 64)
            .inkCard()
        }
        .buttonStyle(.plain)
    }
}
