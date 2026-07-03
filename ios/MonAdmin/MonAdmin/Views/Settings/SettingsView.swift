import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteDoneMessage: String?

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
                Toggle(L10n.t("settings.dark_mode", language: settings.language), isOn: $settings.modeSombre)
                Toggle(L10n.t("settings.high_contrast", language: settings.language), isOn: $settings.contrasteEleve)
                Toggle(L10n.t("settings.notifications", language: settings.language), isOn: $settings.notificationsActives)
            }
            Section(L10n.t("premium.title", language: settings.language)) {
                Button {
                    environment.router.present(.premium)
                } label: {
                    Label(L10n.t("settings.premium", language: settings.language), systemImage: "star.fill")
                }
            }
            Section(L10n.t("settings.about", language: settings.language)) {
                Button(L10n.t("settings.faq", language: settings.language)) { environment.router.present(.faq) }
                Button(L10n.t("settings.privacy", language: settings.language)) { environment.router.present(.confidentialite) }
                Button(L10n.t("settings.cgu", language: settings.language)) { environment.router.present(.cgu) }
                Button(L10n.t("settings.trust_security", language: settings.language)) { environment.router.present(.confiance) }
                Button(L10n.t("settings.pro_offer", language: settings.language)) { environment.router.present(.proB2B) }
            }
            Section {
                Button(L10n.t("settings.reset_onboarding", language: settings.language), role: .destructive) {
                    settings.onboardingComplete = false
                    Task { await settings.persist() }
                    dismiss()
                }
            }
            Section(L10n.t("settings.data_section", language: settings.language)) {
                if let deleteDoneMessage {
                    Label(deleteDoneMessage, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else if isDeleting {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text(L10n.t("settings.delete_data", language: settings.language))
                    }
                } else {
                    Button(L10n.t("settings.delete_data", language: settings.language), role: .destructive) {
                        showDeleteConfirm = true
                    }
                }
            }
        }
        .navigationTitle(L10n.t("settings.title", language: environment.settings.language))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            L10n.t("settings.delete_data_title", language: environment.settings.language),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.t("settings.delete_data_confirm", language: environment.settings.language), role: .destructive) {
                deleteAllData()
            }
            Button(L10n.t("common.cancel", language: environment.settings.language), role: .cancel) {}
        } message: {
            Text(L10n.t("settings.delete_data_msg", language: environment.settings.language))
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L10n.t("common.ok", language: environment.settings.language)) {
                    Task { await settings.persist() }
                    dismiss()
                }
            }
        }
    }

    /// Erase all user data (server + device) and start a fresh anonymous session.
    /// (App Store Guideline 5.1.1)
    private func deleteAllData() {
        isDeleting = true
        Task {
            await DataResetService.eraseAllData(environment: environment)
            isDeleting = false
            deleteDoneMessage = L10n.t("settings.delete_data_done", language: environment.settings.language)
        }
    }
}
