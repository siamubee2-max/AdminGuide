import Foundation

#if canImport(RevenueCat)
import RevenueCat
#endif

struct PremiumPackageOffer: Identifiable, Sendable {
    let id: String
    let title: String
    let price: String
    let plan: PlanTier
}

@MainActor
@Observable
final class PremiumStore {
    private(set) var tier: PlanTier = .free
    private(set) var isLoading = false
    private(set) var lastError: String?
    private(set) var packages: [PremiumPackageOffer] = []
    private(set) var isPurchasing = false

    #if canImport(RevenueCat)
    private var revenueCatPackages: [String: Package] = [:]
    #endif

    /// True only when a real RevenueCat public Apple key is set. Real keys are
    /// prefixed `appl_`; the placeholder in Config.xcconfig is not. When false,
    /// monetization isn't set up yet, so everything is unlocked (unlimited).
    private var isRevenueCatConfigured: Bool {
        APIConfig.revenueCatAPIKey?.hasPrefix("appl_") == true
    }

    /// Public read for the paywall UI: true when a real RevenueCat key is wired,
    /// so the view can decide between the live `PaywallView` and the dev fallback.
    var isConfigured: Bool { isRevenueCatConfigured }

    func configure() {
        #if canImport(RevenueCat)
        guard isRevenueCatConfigured, let key = APIConfig.revenueCatAPIKey else { return }
        Purchases.logLevel = .warn
        Purchases.configure(withAPIKey: key)
        #endif
    }

    func refreshTier() async {
        // UI-test override: force the free tier so paywall/usage gates are testable.
        if ScreenshotMode.forceFreeTier {
            tier = .free
            return
        }
        isLoading = true
        defer { isLoading = false }
        // No real RevenueCat configured → unlock everything (unlimited usage).
        guard isRevenueCatConfigured else {
            tier = .family
            return
        }
        #if canImport(RevenueCat)
        do {
            let info = try await Purchases.shared.customerInfo()
            if info.entitlements["family"]?.isActive == true {
                tier = .family
            } else if info.entitlements["premium"]?.isActive == true {
                tier = .essential
            } else {
                tier = .free
            }
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        #else
        tier = .family
        #endif
    }

    func restorePurchases() async {
        #if canImport(RevenueCat)
        _ = try? await Purchases.shared.restorePurchases()
        await refreshTier()
        #endif
    }

    func loadOfferings() async {
        #if canImport(RevenueCat)
        guard isRevenueCatConfigured else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let offerings = try await Purchases.shared.offerings()
            guard let current = offerings.current else {
                packages = []
                return
            }
            let mapping: [(String, String, PlanTier)] = [
                ("$rc_monthly", "Essentiel — Mensuel", .essential),
                ("$rc_annual", "Essentiel — Annuel", .essential),
                ("$rc_family_monthly", "Famille — Mensuel", .family),
                ("$rc_family_annual", "Famille — Annuel", .family),
            ]
            var offers: [PremiumPackageOffer] = []
            revenueCatPackages = [:]
            for (identifier, title, plan) in mapping {
                guard let pkg = current.package(identifier: identifier)
                    ?? current.availablePackages.first(where: { $0.identifier == identifier })
                else { continue }
                revenueCatPackages[identifier] = pkg
                offers.append(
                    PremiumPackageOffer(
                        id: identifier,
                        title: title,
                        price: pkg.storeProduct.localizedPriceString,
                        plan: plan
                    )
                )
            }
            packages = offers
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        #endif
    }

    func purchase(packageID: String) async {
        #if canImport(RevenueCat)
        guard let pkg = revenueCatPackages[packageID] else { return }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            _ = try await Purchases.shared.purchase(package: pkg)
            await refreshTier()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        #endif
    }

    func requirePremium(router: AppRouter) -> Bool {
        guard tier.isPremium else {
            router.present(.premium)
            return false
        }
        return true
    }

    func requireFamily(router: AppRouter) -> Bool {
        guard tier.isFamily else {
            router.present(.premium)
            return false
        }
        return true
    }
}
