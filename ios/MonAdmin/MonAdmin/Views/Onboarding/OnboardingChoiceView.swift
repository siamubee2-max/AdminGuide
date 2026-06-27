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
                    Text(L10n.t("onboarding.welcome_short", language: environment.settings.language))
                        .appFont(26, weight: .bold)
                        .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    Text(L10n.t("home.subtitle", language: environment.settings.language))
                        .appFont(15)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                }
                .padding(.bottom, InkTheme.Spacing.sm)

                choiceCard(
                    title: L10n.t("onboarding.role_senior", language: environment.settings.language),
                    subtitle: L10n.t("onboarding.role_senior_sub", language: environment.settings.language),
                    symbol: "person.fill",
                    route: .senior,
                    emphasized: true
                )
                choiceCard(
                    title: L10n.t("onboarding.role_helper", language: environment.settings.language),
                    subtitle: L10n.t("onboarding.role_helper_sub", language: environment.settings.language),
                    symbol: "person.2.fill",
                    route: .helper,
                    emphasized: false
                )
                choiceCard(
                    title: L10n.t("onboarding.role_code", language: environment.settings.language),
                    subtitle: L10n.t("onboarding.role_code_sub", language: environment.settings.language),
                    symbol: "link",
                    route: .seniorCode,
                    emphasized: false
                )

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .appFont(14)
                        .foregroundStyle(InkTheme.Colors.accent)
                    Text(L10n.t("onboarding.data_protected", language: environment.settings.language))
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
                            Text(L10n.t("onboarding.recommended", language: environment.settings.language))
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
            Text(L10n.t("onboarding.your_firstname", language: environment.settings.language))
                .appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .padding(.bottom, InkTheme.Spacing.sm)

            TextField(L10n.t("common.firstname", language: environment.settings.language), text: $prenom)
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

            Text(L10n.t("onboarding.firstname_optional", language: environment.settings.language))
                .appFont(13)
                .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                .padding(.top, InkTheme.Spacing.sm)

            Spacer()

            InkPrimaryButton(title: L10n.t("onboarding.start", language: environment.settings.language)) {
                environment.settings.completeOnboarding(prenom: prenom)
            }
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("onboarding.welcome_short", language: environment.settings.language))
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
            Text(L10n.t("onboarding.your_firstname", language: environment.settings.language))
                .appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            InkField(placeholder: L10n.t("common.firstname", language: environment.settings.language), text: $name)

            if let generatedCode {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("onboarding.code_to_share", language: environment.settings.language))
                        .appFont(13, weight: .semibold)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                    Text(generatedCode)
                        .appFont(30, weight: .bold, design: .monospaced)
                        .foregroundStyle(InkTheme.Colors.accent)
                    Text(L10n.t("onboarding.share_code_with_senior", language: environment.settings.language))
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
                InkPrimaryButton(title: L10n.t("onboarding.generate_code", language: environment.settings.language), trailingSystemImage: nil, enabled: !name.isEmpty) {
                    Task {
                        do {
                            generatedCode = try await LinkingService.generateCode(helperName: name)
                        } catch {
                            self.error = L10n.t("onboarding.generate_code_failed", language: environment.settings.language)
                        }
                    }
                }
            } else {
                InkPrimaryButton(title: L10n.t("onboarding.continue", language: environment.settings.language)) {
                    environment.settings.completeOnboarding(prenom: name)
                }
            }
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("onboarding.title_helper", language: environment.settings.language))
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
            Text(L10n.t("onboarding.linking_code", language: environment.settings.language))
                .appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            InkField(placeholder: L10n.t("onboarding.code_6chars", language: environment.settings.language), text: $code)
                .textInputAutocapitalization(.characters)

            if let message {
                Label(message, systemImage: success ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .appFont(15)
                    .foregroundStyle(success ? Color(hex: 0x059669) : Color(hex: 0xDC2626))
            }

            Spacer()

            InkPrimaryButton(title: L10n.t("onboarding.validate", language: environment.settings.language), trailingSystemImage: nil, enabled: !code.isEmpty) {
                Task {
                    let lang = environment.settings.language
                    do {
                        let r = try await LinkingService.validateCode(code)
                        success = r.success
                        message = r.success ? "\(L10n.t("onboarding.linked_to", language: lang)) \(r.helperName ?? L10n.t("onboarding.your_helper", language: lang))" : L10n.t("onboarding.code_invalid", language: lang)
                        if r.success {
                            environment.settings.completeOnboarding(prenom: environment.settings.profile.prenom)
                        }
                    } catch {
                        success = false
                        message = L10n.t("onboarding.validation_error", language: lang)
                    }
                }
            }
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("onboarding.title_senior_code", language: environment.settings.language))
        .navigationBarTitleDisplayMode(.inline)
    }
}
