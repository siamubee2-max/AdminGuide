import Foundation

/// Prépare l’app pour les captures simulateur (`-ScreenshotMode` en argument de lancement).
enum ScreenshotMode {
    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains("-ScreenshotMode")
    }

    @MainActor
    static func prepare(environment: AppEnvironment) {
        guard isActive else { return }
        environment.settings.onboardingComplete = true
        environment.settings.profile.prenom = "Marie"
        environment.settings.language = .fr
        environment.documents.useSampleDocumentsIfEmpty()
    }
}
