import Foundation
import SwiftUI

@MainActor
@Observable
final class SettingsStore {
    var language: AppLanguage = .fr {
        didSet { L10n.current = language }
    }
    var profile: UserProfile = .default
    var fontSize: FontSizeSetting = .normal
    var apparence: AppearanceSetting = .system
    /// Legacy dark-mode boolean, kept only so old persisted snapshots migrate
    /// and older snapshot consumers keep a coherent value. `apparence` rules.
    var modeSombre = false
    var contrasteEleve = false {
        didSet { InkTheme.highContrast = contrasteEleve }
    }
    var onboardingComplete = false
    var notificationsActives = true
    var vitesseVocale = "normal"
    var volumeVocal = 80

    private let defaults = UserDefaults.standard
    private let localKey = "l99.settings"

    var fontMultiplier: CGFloat { fontSize.multiplier }

    func load() async {
        if APIConfig.isSupabaseEnabled,
           let data = try? await SupabaseRESTClient.shared.fetchSettingsJSON(),
           let remote = try? JSONDecoder().decode(SettingsSnapshot.self, from: data) {
            apply(remote)
            return
        }
        if let data = defaults.data(forKey: localKey),
           let local = try? JSONDecoder().decode(SettingsSnapshot.self, from: data) {
            apply(local)
        }
    }

    func persist() async {
        let snapshot = snapshot()
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: localKey)
            if APIConfig.isSupabaseEnabled {
                try? await SupabaseRESTClient.shared.saveSettingsJSON(data)
            }
        }
    }

    func completeOnboarding(prenom: String, route: OnboardingRoute = .senior) {
        profile.prenom = prenom.isEmpty ? "Marie" : prenom
        onboardingComplete = true
        Task { await persist() }
    }

    private func snapshot() -> SettingsSnapshot {
        SettingsSnapshot(
            language: language,
            profile: profile,
            fontSize: fontSize,
            modeSombre: apparence == .sombre,
            contrasteEleve: contrasteEleve,
            onboardingComplete: onboardingComplete,
            notificationsActives: notificationsActives,
            vitesseVocale: vitesseVocale,
            apparence: apparence
        )
    }

    private func apply(_ s: SettingsSnapshot) {
        language = s.language
        profile = s.profile
        fontSize = s.fontSize
        modeSombre = s.modeSombre
        apparence = s.apparence ?? (s.modeSombre ? .sombre : .system)
        contrasteEleve = s.contrasteEleve
        onboardingComplete = s.onboardingComplete
        notificationsActives = s.notificationsActives
        vitesseVocale = s.vitesseVocale
    }
}
