import SwiftUI
#if canImport(RevenueCat)
import RevenueCat
#endif
#if canImport(RevenueCatUI)
import RevenueCatUI
#endif

/// Premium screen.
///
/// When a real RevenueCat key is wired, this renders the **dashboard-configured**
/// `PaywallView` so paywall copy, pricing and layout can be iterated and A/B
/// tested remotely (see the `revenuecat-experiment-analysis` skill) without an
/// App Store release. RevenueCatUI owns the purchase flow — we never call
/// `Purchases.purchase` here — and we only refresh our entitlement tier on the
/// completion callbacks. `PremiumStore` stays the single source of truth for
/// access.
struct PremiumView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content
            .navigationTitle(L10n.t("premium.title", language: environment.settings.language))
            .task { await environment.premium.refreshTier() }
    }

    @ViewBuilder
    private var content: some View {
        if environment.premium.tier.isPremium {
            alreadyPremium
        } else {
            #if canImport(RevenueCatUI)
            if environment.premium.isConfigured {
                // Dashboard template. The sheet (NavigationStack + Cancel button)
                // already provides a dismiss affordance, so no close button here.
                PaywallView()
                    .onPurchaseCompleted { _ in
                        Task {
                            await environment.premium.refreshTier()
                            dismiss()
                        }
                    }
                    .onRestoreCompleted { _ in
                        Task { await environment.premium.refreshTier() }
                    }
            } else {
                notConfigured
            }
            #else
            notConfigured
            #endif
        }
    }

    // MARK: - States that aren't the live paywall

    /// Shown to existing subscribers — never show a paywall to someone who already paid.
    private var alreadyPremium: some View {
        ScrollView {
            VStack(spacing: InkTheme.Spacing.lg) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(InkTheme.Colors.accent)
                    .accessibilityHidden(true)
                Text(L10n.t("premium.title", language: environment.settings.language))
                    .font(.title.bold())
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                Text("\(L10n.t("premium.current_plan", language: environment.settings.language)) : \(tierLabel)")
                    .font(.headline)
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))

                featureRow(L10n.t("premium.feature_unlimited_scans", language: environment.settings.language), "camera.fill")
                featureRow(L10n.t("premium.feature_voice", language: environment.settings.language), "speaker.wave.2.fill")
                featureRow(L10n.t("premium.feature_family", language: environment.settings.language), "person.2.fill")

                Button(L10n.t("premium.restore", language: environment.settings.language)) {
                    Task { await environment.premium.restorePurchases() }
                }
                .tint(InkTheme.Colors.accent)
            }
            .padding(InkTheme.Spacing.lg)
            .frame(maxWidth: .infinity)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
    }

    /// Dev/preview fallback: no real key, so monetization is off and everything
    /// is unlocked. Keep the wiring hint visible for whoever sets RevenueCat up.
    private var notConfigured: some View {
        ScrollView {
            VStack(spacing: InkTheme.Spacing.lg) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(InkTheme.Colors.accent)
                    .accessibilityHidden(true)
                Text(L10n.t("premium.title", language: environment.settings.language))
                    .font(.title.bold())
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                Text(L10n.t("premium.pitch", language: environment.settings.language))
                    .multilineTextAlignment(.center)
                    .font(.body)
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))

                featureRow(L10n.t("premium.feature_unlimited_scans", language: environment.settings.language), "camera.fill")
                featureRow(L10n.t("premium.feature_voice", language: environment.settings.language), "speaker.wave.2.fill")
                featureRow(L10n.t("premium.feature_family", language: environment.settings.language), "person.2.fill")

                Text(L10n.t("premium.unavailable", language: environment.settings.language))
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(InkTheme.Colors.tertiaryText)
                #if DEBUG
                // Dev-only setup hint; end users only see the message above.
                Text("Configurez RevenueCat (REVENUECAT_API_KEY `appl_…` + une Offering avec Paywall) pour activer l'écran d'achat.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(InkTheme.Colors.tertiaryText)
                #endif
            }
            .padding(InkTheme.Spacing.lg)
            .frame(maxWidth: .infinity)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
    }

    private var tierLabel: String {
        let lang = environment.settings.language
        switch environment.premium.tier {
        case .free: return L10n.t("plan.free", language: lang)
        case .essential: return L10n.t("plan.essential", language: lang)
        case .family: return L10n.t("plan.family", language: lang)
        }
    }

    private func featureRow(_ text: String, _ symbol: String) -> some View {
        HStack(spacing: InkTheme.Spacing.md) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .frame(width: 32)
                .accessibilityHidden(true)
            Text(text)
                .font(.body)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(InkTheme.Colors.accent)
                .accessibilityHidden(true)
        }
        .padding(InkTheme.Spacing.md)
        .inkCard()
    }
}
