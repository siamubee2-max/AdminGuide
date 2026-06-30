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
    var modeSombre = false
    var contrasteEleve = false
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

    /// Reset profile + preferences to defaults after a data deletion, keeping
    /// only the chosen language (a UI preference, not personal data).
    /// (App Store Guideline 5.1.1)
    func reset() {
        let keepLanguage = language
        profile = .default
        fontSize = .normal
        modeSombre = false
        contrasteEleve = false
        onboardingComplete = false
        notificationsActives = true
        vitesseVocale = "normal"
        volumeVocal = 80
        language = keepLanguage
        defaults.removeObject(forKey: localKey)
    }

    private func snapshot() -> SettingsSnapshot {
        SettingsSnapshot(
            language: language,
            profile: profile,
            fontSize: fontSize,
            modeSombre: modeSombre,
            contrasteEleve: contrasteEleve,
            onboardingComplete: onboardingComplete,
            notificationsActives: notificationsActives,
            vitesseVocale: vitesseVocale
        )
    }

    private func apply(_ s: SettingsSnapshot) {
        language = s.language
        profile = s.profile
        fontSize = s.fontSize
        modeSombre = s.modeSombre
        contrasteEleve = s.contrasteEleve
        onboardingComplete = s.onboardingComplete
        notificationsActives = s.notificationsActives
        vitesseVocale = s.vitesseVocale
    }
}
