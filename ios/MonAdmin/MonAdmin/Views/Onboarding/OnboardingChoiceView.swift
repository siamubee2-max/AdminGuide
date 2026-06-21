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
                        .appFont(20)
                        .foregroundStyle(InkTheme.Colors.paper(colorScheme))
                        .frame(width: 38, height: 38)
                        .background(
                            InkTheme.Colors.foreground(colorScheme),
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                        )
                        .accessibilityHidden(true)
                    Text("AdminGuide")
                        .appFont(18, weight: .semibold)
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                }
                .padding(.top, InkTheme.Spacing.sm)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Bienvenue")
                        .appFont(26, weight: .bold)
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    Text(L10n.t("home.subtitle", language: environment.settings.language))
                        .appFont(15)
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
                        .appFont(14)
                        .foregroundStyle(InkTheme.Colors.accent)
                    Text("Vos données sont protégées")
                        .appFont(13)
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
                    .appFont(22)
                    .foregroundStyle(emphasized ? InkTheme.Colors.accent : InkTheme.Colors.foreground(colorScheme))
                    .frame(width: 46, height: 46)
                    .background(
                        emphasized ? InkTheme.Colors.accentTint : InkTheme.Colors.tile(colorScheme),
                        in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title)
                            .appFont(17, weight: .semibold)
                            .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                        if emphasized {
                            Text("Conseillé")
                                .appFont(11, weight: .medium)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 1)
                                .background(InkTheme.Colors.accent, in: Capsule())
                        }
                    }
                    Text(subtitle)
                        .appFont(14)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .appFont(18, weight: .semibold)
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
                .appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .padding(.bottom, InkTheme.Spacing.sm)

            TextField("Prénom", text: $prenom)
                .appFont(17)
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
                .appFont(13)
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
    @Environment(\.colorScheme) private var colorScheme
    @State private var name = ""
    @State private var generatedCode: String?
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: InkTheme.Spacing.md) {
            Text("Votre prénom")
                .appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            InkField(placeholder: "Prénom", text: $name)

            if let generatedCode {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Code à partager")
                        .appFont(13, weight: .semibold)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                    Text(generatedCode)
                        .appFont(30, weight: .bold, design: .monospaced)
                        .foregroundStyle(InkTheme.Colors.accent)
                    Text("Communiquez ce code au senior.")
                        .appFont(14)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(InkTheme.Spacing.lg)
                .background(InkTheme.Colors.accentTint, in: RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous))
            }

            if let error {
                Text(error)
                    .appFont(14)
                    .foregroundStyle(Color(hex: 0xDC2626))
            }

            Spacer()

            if generatedCode == nil {
                InkPrimaryButton(title: "Générer un code", trailingSystemImage: nil, enabled: !name.isEmpty) {
                    Task {
                        do {
                            generatedCode = try await LinkingService.generateCode(helperName: name)
                        } catch {
                            self.error = "Impossible de générer le code."
                        }
                    }
                }
            } else {
                InkPrimaryButton(title: "Continuer") {
                    environment.settings.completeOnboarding(prenom: name)
                }
            }
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle("Aidant")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct OnboardingSeniorCodeView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    @State private var code = ""
    @State private var message: String?
    @State private var success = false

    var body: some View {
        VStack(alignment: .leading, spacing: InkTheme.Spacing.md) {
            Text("Code de liaison")
                .appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            InkField(placeholder: "Code à 6 caractères", text: $code)
                .textInputAutocapitalization(.characters)

            if let message {
                Label(message, systemImage: success ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .appFont(15)
                    .foregroundStyle(success ? Color(hex: 0x059669) : Color(hex: 0xDC2626))
            }

            Spacer()

            InkPrimaryButton(title: "Valider", trailingSystemImage: nil, enabled: !code.isEmpty) {
                Task {
                    do {
                        let r = try await LinkingService.validateCode(code)
                        success = r.success
                        message = r.success ? "Lié à \(r.helperName ?? "votre aidant")" : "Code invalide"
                        if r.success {
                            environment.settings.completeOnboarding(prenom: environment.settings.profile.prenom)
                        }
                    } catch {
                        success = false
                        message = "Erreur de validation"
                    }
                }
            }
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle("Code senior")
        .navigationBarTitleDisplayMode(.inline)
    }
}
