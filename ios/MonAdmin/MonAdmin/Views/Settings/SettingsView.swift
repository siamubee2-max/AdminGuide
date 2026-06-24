import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = environment.settings
        Form {
            Section(L10n.t("settings.profile", language: environment.settings.language)) {
                TextField("Prénom", text: $settings.profile.prenom)
                TextField("Nom", text: $settings.profile.nom)
                TextField("Téléphone", text: $settings.profile.telephone)
                TextField("Adresse", text: $settings.profile.adresse)
                Picker("Langue", selection: $settings.language) {
                    ForEach(AppLanguage.allCases, id: \.self) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
            }
            Section(L10n.t("settings.display", language: environment.settings.language)) {
                Picker("Taille du texte", selection: $settings.fontSize) {
                    ForEach(FontSizeSetting.allCases, id: \.self) { size in
                        Text(size.label).tag(size)
                    }
                }
                Toggle("Mode sombre", isOn: $settings.modeSombre)
                Toggle("Contraste élevé", isOn: $settings.contrasteEleve)
                Toggle("Notifications", isOn: $settings.notificationsActives)
            }
            Section(L10n.t("settings.about", language: environment.settings.language)) {
                Button("FAQ") { environment.router.present(.faq) }
                Button("Confidentialité") { environment.router.present(.confidentialite) }
                Button("CGU") { environment.router.present(.cgu) }
                Button("Confiance & sécurité") { environment.router.present(.confiance) }
                Button("Offre professionnelle") { environment.router.present(.proB2B) }
            }
            Section {
                Button("Réinitialiser l'onboarding", role: .destructive) {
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
