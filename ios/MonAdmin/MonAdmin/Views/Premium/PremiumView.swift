import SwiftUI

struct PremiumView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: InkTheme.Spacing.lg) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(InkTheme.Colors.accent)
                Text(L10n.t("premium.title"))
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                Text("Scans illimités, lecture vocale, partage famille et export PDF.")
                    .multilineTextAlignment(.center)
                    .font(.system(size: 18))
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))

                featureRow("Scans illimités", "camera.fill")
                featureRow("Lecture vocale", "speaker.wave.2.fill")
                featureRow("Partage famille", "person.2.fill")

                Text("Plan actuel : \(tierLabel)")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))

                if environment.premium.isLoading {
                    ProgressView()
                }

                #if canImport(RevenueCat)
                if environment.premium.packages.isEmpty, !environment.premium.isLoading {
                    Text("Configurez les offres dans RevenueCat (identifiants $rc_monthly, $rc_annual, etc.).")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                }
                ForEach(environment.premium.packages) { offer in
                    Button {
                        Task { await environment.premium.purchase(packageID: offer.id) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(offer.title)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                                Text(offer.price)
                                    .font(.subheadline)
                                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                            }
                            Spacer()
                            if environment.premium.isPurchasing {
                                ProgressView()
                            } else {
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(InkTheme.Colors.tertiaryText)
                            }
                        }
                        .padding(InkTheme.Spacing.md)
                        .inkCard()
                    }
                    .buttonStyle(.plain)
                    .disabled(environment.premium.isPurchasing)
                }
                #else
                Text("Ajoutez RevenueCat via SPM et REVENUECAT_API_KEY dans Config.xcconfig.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                #endif

                if let error = environment.premium.lastError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(Color(hex: 0xDC2626))
                        .multilineTextAlignment(.center)
                }

                Button(L10n.t("premium.restore")) {
                    Task { await environment.premium.restorePurchases() }
                }
                .tint(InkTheme.Colors.accent)
            }
            .padding(InkTheme.Spacing.lg)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("premium.title"))
        .task {
            await environment.premium.loadOfferings()
            await environment.premium.refreshTier()
        }
    }

    private var tierLabel: String {
        switch environment.premium.tier {
        case .free: "Gratuit"
        case .essential: "Essentiel"
        case .family: "Famille"
        }
    }

    private func featureRow(_ text: String, _ symbol: String) -> some View {
        HStack(spacing: InkTheme.Spacing.md) {
            Image(systemName: symbol)
                .font(.system(size: 20))
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .frame(width: 32)
            Text(text)
                .font(.system(size: 17))
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(InkTheme.Colors.accent)
        }
        .padding(InkTheme.Spacing.md)
        .inkCard()
    }
}
