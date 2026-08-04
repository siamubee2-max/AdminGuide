import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = environment.settings
        Form {
            Section(L10n.t("settings.profile", language: environment.settings.language)) {
                TextField(L10n.t("common.firstname", language: settings.language), text: $settings.profile.prenom)
                TextField(L10n.t("settings.lastname", language: settings.language), text: $settings.profile.nom)
                TextField(L10n.t("settings.phone", language: settings.language), text: $settings.profile.telephone)
                TextField(L10n.t("settings.address", language: settings.language), text: $settings.profile.adresse)
                Picker(L10n.t("settings.language_picker", language: settings.language), selection: $settings.language) {
                    ForEach(AppLanguage.allCases, id: \.self) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
            }
            Section(L10n.t("settings.display", language: settings.language)) {
                Picker(L10n.t("settings.text_size", language: settings.language), selection: $settings.fontSize) {
                    ForEach(FontSizeSetting.allCases, id: \.self) { size in
                        Text(size.localizedLabel(settings.language)).tag(size)
                    }
                }
                Picker(L10n.t("settings.appearance", language: settings.language), selection: $settings.apparence) {
                    ForEach(AppearanceSetting.allCases, id: \.self) { mode in
                        Text(mode.localizedLabel(settings.language)).tag(mode)
                    }
                }
                Toggle(L10n.t("settings.high_contrast", language: settings.language), isOn: $settings.contrasteEleve)
                Toggle(L10n.t("settings.notifications", language: settings.language), isOn: $settings.notificationsActives)
            }
            Section(L10n.t("settings.about", language: settings.language)) {
                Button(L10n.t("settings.faq", language: settings.language)) { environment.router.present(.faq) }
                Button(L10n.t("settings.privacy", language: settings.language)) { environment.router.present(.confidentialite) }
                Button(L10n.t("settings.cgu", language: settings.language)) { environment.router.present(.cgu) }
                Button(L10n.t("settings.trust_security", language: settings.language)) { environment.router.present(.confiance) }
                Button(L10n.t("settings.guides", language: settings.language)) { environment.router.present(.communaute) }
                Button(L10n.t("settings.pro_offer", language: settings.language)) { environment.router.present(.proB2B) }
            }
            Section {
                Button(L10n.t("settings.reset_onboarding", language: settings.language), role: .destructive) {
                    settings.onboardingComplete = false
                    Task { await settings.persist() }
                    dismiss()
                }
            }
        }
        .navigationTitle(L10n.t("settings.title", language: environment.settings.language))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L10n.t("common.ok", language: environment.settings.language)) {
                    Task { await settings.persist() }
                    dismiss()
                }
            }
        }
    }
}
