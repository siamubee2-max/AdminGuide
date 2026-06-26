import Foundation

/// Prépare l’app pour les captures simulateur (`-ScreenshotMode` en argument de lancement).
enum ScreenshotMode {
    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains("-ScreenshotMode")
    }

    /// Test-only launch flags (set via `XCUIApplication.launchArguments`).
    ///
    /// `-UITestFreeTier` forces the free tier so the paywall and usage gates are
    /// reachable in UI tests — in production `PremiumStore.refreshTier()` fails
    /// open to `.family` when RevenueCat isn't configured.
    static var forceFreeTier: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITestFreeTier")
    }

    /// `-UITestShowAnalysis` presents a sample analysis result on launch so the
    /// scan-result screen is reachable in UI tests without a real camera scan.
    static var showAnalysisResult: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITestShowAnalysis")
    }

    /// `-UITestReset` wipes locally-persisted state so each UI test starts from a
    /// clean, deterministic slate (no onboarding/scan/tier leakage between tests).
    static var shouldReset: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITestReset")
    }

    static func resetPersistence() {
        let d = UserDefaults.standard
        for key in d.dictionaryRepresentation().keys where key.hasPrefix("l99.") {
            d.removeObject(forKey: key)
        }
    }

    @MainActor
    static func prepare(environment: AppEnvironment) {
        guard isActive else { return }
        environment.settings.onboardingComplete = true
        environment.settings.profile.prenom = "Marie"
        environment.settings.language = .fr
        environment.documents.useSampleDocumentsIfEmpty(language: environment.settings.language)
        if showAnalysisResult {
            environment.router.present(.analysis(sampleAnalysis, imagePath: nil))
        }
    }

    private static let sampleAnalysis = AIService.AnalysisResult(
        type: "Facture", organisme: "EDF", titre: "Facture de test",
        categorie: .energie, urgence: .orange, urgenceLabel: "Cette semaine",
        montant: "42 €", dateLimite: "1 juillet 2026",
        explication: "Ceci est une explication de test.", action: "Payer la facture.",
        contenuBrut: nil
    )
}
