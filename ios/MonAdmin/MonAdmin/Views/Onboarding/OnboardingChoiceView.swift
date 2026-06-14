import SwiftUI

struct OnboardingChoiceView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    var onSelect: (OnboardingRoute) -> Void = { _ in }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InkTheme.Spacing.md) {
                HStack(spacing: 10) {
                    Image(systemName: "envelope.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(InkTheme.Colors.paper(colorScheme))
                        .frame(width: 38, height: 38)
                        .background(
                            InkTheme.Colors.foreground(colorScheme),
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                        )
                    Text("MonAdmin")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                }
                .padding(.top, InkTheme.Spacing.sm)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Bienvenue")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    Text(L10n.t("home.subtitle", language: environment.settings.language))
                        .font(.system(size: 15))
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                }
                .padding(.bottom, InkTheme.Spacing.sm)

                choiceCard(
                    title: "Je suis senior",
                    subtitle: "Je gère mes courriers moi-même",
                    symbol: "person.fill",
                    route: .senior,
                    emphasized: true
                )
                choiceCard(
                    title: "Je suis aidant",
                    subtitle: "J'aide un proche à distance",
                    symbol: "person.2.fill",
                    route: .helper,
                    emphasized: false
                )
                choiceCard(
                    title: "J'ai un code",
                    subtitle: "Mon aidant m'a donné un code",
                    symbol: "link",
                    route: .seniorCode,
                    emphasized: false
                )

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(InkTheme.Colors.accent)
                    Text("Vos données sont protégées")
                        .font(.system(size: 13))
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                }
                .frame(maxWidth: .infinity)
                .padding(.top, InkTheme.Spacing.md)
            }
            .padding(InkTheme.Spacing.lg)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
    }

    private func choiceCard(title: String, subtitle: String, symbol: String, route: OnboardingRoute, emphasized: Bool) -> some View {
        Button { onSelect(route) } label: {
            HStack(spacing: InkTheme.Spacing.md) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                    .foregroundStyle(emphasized ? InkTheme.Colors.accent : InkTheme.Colors.foreground(colorScheme))
                    .frame(width: 46, height: 46)
                    .background(
                        emphasized ? InkTheme.Colors.accentTint : InkTheme.Colors.tile(colorScheme),
                        in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                        if emphasized {
                            Text("Conseillé")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 1)
                                .background(InkTheme.Colors.accent, in: Capsule())
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 14))
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(emphasized ? InkTheme.Colors.foreground(colorScheme) : InkTheme.Colors.tertiaryText)
            }
            .padding(InkTheme.Spacing.md)
            .frame(minHeight: 72)
            .background(
                InkTheme.Colors.surface(colorScheme),
                in: RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous)
                    .strokeBorder(
                        emphasized ? InkTheme.Colors.foreground(colorScheme) : InkTheme.Colors.hairline(colorScheme),
                        lineWidth: emphasized ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

struct OnboardingSeniorView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    @State private var prenom = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Votre prénom")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .padding(.bottom, InkTheme.Spacing.sm)

            TextField("Prénom", text: $prenom)
                .font(.system(size: 17))
                .padding(.horizontal, 16)
                .frame(height: 56)
                .background(
                    InkTheme.Colors.surface(colorScheme),
                    in: RoundedRectangle(cornerRadius: InkTheme.Radius.button, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: InkTheme.Radius.button, style: .continuous)
                        .strokeBorder(InkTheme.Colors.accent, lineWidth: 1.5)
                )

            Text("Facultatif — vous pourrez le changer plus tard")
                .font(.system(size: 13))
                .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                .padding(.top, InkTheme.Spacing.sm)

            Spacer()

            InkPrimaryButton(title: "Commencer") {
                environment.settings.completeOnboarding(prenom: prenom)
            }
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle("Bienvenue")
        .navigationBarTitleDisplayMode(.inline)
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
