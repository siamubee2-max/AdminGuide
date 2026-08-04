import SwiftUI

/// Ink design system — premium, international, accent-sparing.
///
/// Near-black ink on warm off-white paper, with a SINGLE accent reserved for
/// what matters (recommended item, active field, badges). Carries no national
/// or "tech-pastel" connotation; reads trustworthy across every market.
/// Reuses `Color(hex:)` defined in `L99Theme.swift`.
enum InkTheme {
    /// Mirrors Settings → "Contraste élevé". Written from the main actor only
    /// (SettingsStore.didSet); the static color funcs below read it so every
    /// call site picks up the stronger palette without threading a parameter
    /// through all views. Views are rebuilt on toggle via `.id(...)` in
    /// `RootView`, because changing this flag alone does not invalidate SwiftUI.
    nonisolated(unsafe) static var highContrast = false

    enum Colors {
        static let ink = Color(hex: 0x18181B)
        static let accent = Color(hex: 0x2D5BFF)
        static let accentTint = Color(hex: 0xE8EEFF)
        static let tertiaryText = Color(hex: 0xA1A1AA)

        static func paper(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0x0E0E10) : Color(hex: 0xFAFAF9)
        }

        static func surface(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0x1C1C1F) : Color(hex: 0xFFFFFF)
        }

        /// Primary text / ink-led elements; inverts in dark mode.
        static func foreground(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0xFAFAF9) : ink
        }

        static func secondary(_ scheme: ColorScheme) -> Color {
            if highContrast {
                return scheme == .dark ? Color(hex: 0xD4D4D8) : Color(hex: 0x3F3F46)
            }
            return scheme == .dark ? Color(hex: 0xA1A1AA) : Color(hex: 0x71717A)
        }

        static func hairline(_ scheme: ColorScheme) -> Color {
            if highContrast {
                return scheme == .dark ? Color(hex: 0x52525B) : Color(hex: 0xA1A1AA)
            }
            return scheme == .dark ? Color(hex: 0x2A2A2E) : Color(hex: 0xEAEAE8)
        }

        static func tile(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0x26262A) : Color(hex: 0xF4F4F5)
        }

        // Semantic status colors (urgency badges, errors, amounts). Lighter
        // variants in dark mode keep them readable on near-black paper.
        static func success(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0x34D399) : Color(hex: 0x059669)
        }

        static func warning(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0xFBBF24) : Color(hex: 0xD97706)
        }

        static func danger(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0xF87171) : Color(hex: 0xDC2626)
        }
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 14
        static let lg: CGFloat = 20
        static let xl: CGFloat = 28
    }

    enum Radius {
        static let tile: CGFloat = 12
        static let card: CGFloat = 16
        static let button: CGFloat = 14
    }
}

/// Standard ink surface card: white/dark surface, hairline border (or a 2px
/// ink border when emphasized), rounded corners. Reads its own color scheme.
struct InkCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var emphasized: Bool = false

    func body(content: Content) -> some View {
        content
            .background(
                InkTheme.Colors.surface(scheme),
                in: RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous)
                    .strokeBorder(
                        emphasized ? InkTheme.Colors.foreground(scheme) : InkTheme.Colors.hairline(scheme),
                        lineWidth: emphasized ? 2 : 1
                    )
            )
    }
}

extension View {
    func inkCard(emphasized: Bool = false) -> some View {
        modifier(InkCard(emphasized: emphasized))
    }
}

/// Charter press feedback (< 150 ms): scale 0.98 with a slight dim. The scale
/// is skipped when the user enables Reduce Motion — the opacity change (a
/// crossfade, allowed under reduced motion) still signals the press.
struct InkPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Primary call-to-action. Filled with ink (inverts in dark mode) — the
/// premium "black button" gesture. Never confusable with an input field.
struct InkPrimaryButton: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    var leadingSystemImage: String? = nil
    var trailingSystemImage: String? = "arrow.right"
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let leadingSystemImage {
                    Image(systemName: leadingSystemImage).appFont(18, weight: .semibold)
                }
                Text(title).appFont(17, weight: .semibold)
                if let trailingSystemImage {
                    Image(systemName: trailingSystemImage).appFont(18, weight: .semibold)
                }
            }
            // ≥ 72 pt: senior-friendly primary CTA height (design charter).
            .frame(maxWidth: .infinity, minHeight: 72)
            .foregroundStyle(InkTheme.Colors.paper(scheme))
            .background(
                InkTheme.Colors.foreground(scheme),
                in: RoundedRectangle(cornerRadius: InkTheme.Radius.button, style: .continuous)
            )
        }
        .buttonStyle(InkPressStyle())
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
    }
}

/// Shared ink text field used across the onboarding flows.
struct InkField: View {
    @Environment(\.colorScheme) private var scheme
    let placeholder: String
    @Binding var text: String

    var body: some View {
        TextField(placeholder, text: $text)
            .appFont(17)
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(
                InkTheme.Colors.surface(scheme),
                in: RoundedRectangle(cornerRadius: InkTheme.Radius.button, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: InkTheme.Radius.button, style: .continuous)
                    .strokeBorder(InkTheme.Colors.accent, lineWidth: 1.5)
            )
    }
}
