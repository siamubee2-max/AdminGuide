import SwiftUI

@MainActor
@Observable
final class AppEnvironment {
    let settings = SettingsStore()
    let documents = DocumentStore()
    let history = HistoryStore()
    let family = FamilyStore()
    let usage = UsageStore()
    let premium = PremiumStore()
    let router = AppRouter()

    var colorScheme: ColorScheme? {
        settings.modeSombre ? .dark : .light
    }

    func bootstrap() async {
        if ScreenshotMode.shouldReset {
            ScreenshotMode.resetPersistence()
        }
        if ScreenshotMode.isActive {
            ScreenshotMode.prepare(environment: self)
        }
        premium.configure()
        usage.load()
        await settings.load()
        await documents.load(language: settings.language)
        await history.load()
        await family.load()
        await premium.refreshTier()
        await usage.refreshRemaining(tier: premium.tier)
        ScreenshotMode.prepare(environment: self)
    }
}
