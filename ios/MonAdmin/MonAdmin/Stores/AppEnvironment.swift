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
        if ScreenshotMode.isActive {
            ScreenshotMode.prepare(environment: self)
        }
        premium.configure()
        usage.load()
        await settings.load()
        await documents.load()
        await history.load()
        await family.load()
        await premium.refreshTier()
        ScreenshotMode.prepare(environment: self)
    }
}
