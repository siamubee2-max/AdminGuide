import SwiftUI

struct PremiumView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: L99Theme.Spacing.lg) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(L99Theme.Colors.accent)
                Text(L10n.t("premium.title"))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text("Scans illimités, lecture vocale, partage famille et export PDF.")
                    .multilineTextAlignment(.center)
                    .l99Body(18)
                    .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))

                featureRow("Scans illimités", "camera.fill")
                featureRow("Lecture vocale", "speaker.wave.2.fill")
                featureRow("Partage famille", "person.2.fill")

                Text("Plan actuel : \(tierLabel)")
                    .l99Label(16)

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
                                Text(offer.title).font(.headline)
                                Text(offer.price).font(.subheadline)
                            }
                            Spacer()
                            if environment.premium.isPurchasing {
                                ProgressView()
                            } else {
                                Image(systemName: "chevron.right")
                            }
                        }
                        .padding(L99Theme.Spacing.md)
                        .l99GlassCard()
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
                        .foregroundStyle(L99Theme.Colors.destructive)
                        .multilineTextAlignment(.center)
                }

                Button(L10n.t("premium.restore")) {
                    Task { await environment.premium.restorePurchases() }
                }
            }
            .padding(L99Theme.Spacing.lg)
        }
        .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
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
        HStack {
            Image(systemName: symbol)
                .frame(width: 32)
                .foregroundStyle(L99Theme.Colors.primary)
            Text(text).l99Body(17)
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(L99Theme.Colors.accent)
        }
        .padding(L99Theme.Spacing.md)
        .l99GlassCard()
    }
}
