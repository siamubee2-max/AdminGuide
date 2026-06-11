import SwiftUI

struct OnboardingChoiceView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    var onSelect: (OnboardingRoute) -> Void = { _ in }

    var body: some View {
        ScrollView {
            VStack(spacing: L99Theme.Spacing.lg) {
                Text(L10n.t("onboarding.welcome"))
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .multilineTextAlignment(.center)

                choiceCard(
                    title: "Je suis senior",
                    subtitle: "Je gère mes courriers moi-même",
                    symbol: "person.fill",
                    route: .senior
                )
                choiceCard(
                    title: "Je suis aidant",
                    subtitle: "J'aide un proche à distance",
                    symbol: "person.2.fill",
                    route: .helper
                )
                choiceCard(
                    title: "J'ai un code",
                    subtitle: "Mon aidant m'a donné un code",
                    symbol: "link",
                    route: .seniorCode
                )
            }
            .padding(L99Theme.Spacing.lg)
        }
        .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
    }

    private func choiceCard(title: String, subtitle: String, symbol: String, route: OnboardingRoute) -> some View {
        Button { onSelect(route) } label: {
            HStack(spacing: L99Theme.Spacing.md) {
                Image(systemName: symbol)
                    .font(.system(size: 28))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(L99Theme.Colors.primary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).l99Label(20)
                    Text(subtitle)
                        .font(.system(size: 16))
                        .foregroundStyle(L99Theme.Colors.secondaryText(colorScheme))
                }
                Spacer()
                Image(systemName: "chevron.right")
            }
            .padding(L99Theme.Spacing.lg)
            .frame(minHeight: 72)
        }
        .buttonStyle(.plain)
        .l99GlassCard(interactive: true)
    }
}

struct OnboardingSeniorView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var prenom = ""

    var body: some View {
        Form {
            Section("Votre prénom") {
                TextField("Prénom", text: $prenom)
                    .font(.system(size: 20))
            }
            Section {
                Button(L10n.t("onboarding.start")) {
                    environment.settings.completeOnboarding(prenom: prenom)
                }
                .disabled(prenom.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Bienvenue")
    }
}

struct OnboardingHelperView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var name = ""
    @State private var generatedCode: String?
    @State private var error: String?

    var body: some View {
        Form {
            Section("Votre nom") {
                TextField("Prénom", text: $name)
            }
            if let generatedCode {
                Section("Code à partager") {
                    Text(generatedCode)
                        .font(.system(size: 28, weight: .bold, design: .monospaced))
                    Text("Communiquez ce code au senior.")
                        .font(.footnote)
                }
            }
            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }
            Section {
                Button("Générer un code") {
                    Task {
                        do {
                            generatedCode = try await LinkingService.generateCode(helperName: name)
                        } catch {
                            self.error = "Impossible de générer le code."
                        }
                    }
                }
                .disabled(name.isEmpty)
                Button("Continuer") {
                    environment.settings.completeOnboarding(prenom: name)
                }
            }
        }
        .navigationTitle("Aidant")
    }
}

struct OnboardingSeniorCodeView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var code = ""
    @State private var message: String?

    var body: some View {
        Form {
            Section("Code de liaison") {
                TextField("Code à 6 caractères", text: $code)
                    .textInputAutocapitalization(.characters)
            }
            if let message {
                Section { Text(message) }
            }
            Section {
                Button("Valider") {
                    Task {
                        do {
                            let r = try await LinkingService.validateCode(code)
                            message = r.success ? "Lié à \(r.helperName ?? "votre aidant")" : "Code invalide"
                            if r.success {
                                environment.settings.completeOnboarding(prenom: environment.settings.profile.prenom)
                            }
                        } catch {
                            message = "Erreur de validation"
                        }
                    }
                }
            }
        }
        .navigationTitle("Code senior")
    }
}
