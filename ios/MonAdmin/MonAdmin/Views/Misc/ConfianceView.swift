import SwiftUI

struct ConfianceView: View {
    @Environment(AppEnvironment.self) private var environment

    private var lang: AppLanguage { environment.settings.language }

    var body: some View {
        List {
            Label(L10n.t("trust.https", language: lang), systemImage: "lock.shield.fill")
            Label(L10n.t("trust.hosting", language: lang), systemImage: "server.rack")
            Label(L10n.t("trust.no_resale", language: lang), systemImage: "hand.raised.fill")
            Label(L10n.t("trust.ai_server", language: lang), systemImage: "cpu")
        }
        .navigationTitle(L10n.t("trust.title", language: lang))
    }
}


struct ProB2BView: View {
    @Environment(AppEnvironment.self) private var environment

    @State private var structure = ""
    @State private var name = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var residents = ""
    @State private var message = ""
    @State private var feedback: String?

    private var lang: AppLanguage { environment.settings.language }

    var body: some View {
        Form {
            Section(L10n.t("b2b.section_structure", language: lang)) {
                TextField(L10n.t("b2b.structure_name", language: lang), text: $structure)
                TextField(L10n.t("b2b.contact", language: lang), text: $name)
                TextField(L10n.t("b2b.email", language: lang), text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                TextField(L10n.t("b2b.phone", language: lang), text: $phone)
                    .keyboardType(.phonePad)
                TextField(L10n.t("b2b.residents", language: lang), text: $residents)
                    .keyboardType(.numberPad)
            }
            Section(L10n.t("b2b.section_message", language: lang)) {
                TextField(L10n.t("b2b.your_need", language: lang), text: $message, axis: .vertical)
                    .lineLimit(4...8)
            }
            if let feedback {
                Section { Text(feedback) }
            }
            Section {
                Button(L10n.t("b2b.send", language: lang)) {
                    Task {
                        do {
                            feedback = try await B2BService.submitContact(
                                B2BService.ContactRequest(
                                    structure: structure,
                                    name: name,
                                    email: email,
                                    phone: phone.isEmpty ? nil : phone,
                                    residents: residents.isEmpty ? nil : residents,
                                    message: message.isEmpty ? nil : message
                                )
                            )
                        } catch {
                            feedback = L10n.t("b2b.error", language: lang)
                        }
                    }
                }
            }
        }
        .navigationTitle(L10n.t("b2b.title", language: lang))
    }
}
