import SwiftUI
import UIKit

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

        // MARK: - WCAG AA variants
        //
        // The semantic colors above are tuned for icons and borders (WCAG 1.4.11,
        // 3:1). Used as *text on their own tinted fill* they measure 2,5–4,2:1 —
        // below the 4,5:1 required for normal text (WCAG 1.4.3). Measured on the
        // theme's own fills: `accent` as a `.bordered` button label gives 4,2:1 in
        // light mode and 2,9:1 in dark; the urgency badge gives 3,8:1 (red) and
        // 2,7:1 (orange) in light mode. The helpers below darken the tint in light
        // mode and lighten it (same hue) in dark mode until it clears AA, so the
        // semantic color still reads as red/orange/blue rather than collapsing to
        // neutral ink.

        /// Worst surface behind a tinted fill: `accentTint` is the darkest light
        /// surface of the app and `tile` the lightest dark one, so a tinted label
        /// composited over them reaches its lowest contrast there. Measuring
        /// against them keeps every other surface passing.
        private static func worstSurface(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? tile(.dark) : accentTint
        }

        /// sRGB components (0…1). All theme colors are built with `Color(hex:)`,
        /// which pins `.sRGB`, so this round-trips without gamut surprises.
        private static func rgb(_ color: Color) -> [CGFloat] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
            return [r, g, b]
        }

        private static func color(_ c: [CGFloat]) -> Color {
            Color(.sRGB, red: c[0], green: c[1], blue: c[2], opacity: 1)
        }

        private static func composite(_ fg: [CGFloat], _ bg: [CGFloat], _ opacity: CGFloat) -> [CGFloat] {
            fg.enumerated().map { index, value in value * opacity + bg[index] * (1 - opacity) }
        }

        /// WCAG relative luminance.
        private static func luminance(_ c: [CGFloat]) -> CGFloat {
            func channel(_ v: CGFloat) -> CGFloat {
                v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(c[0]) + 0.7152 * channel(c[1]) + 0.0722 * channel(c[2])
        }

        /// WCAG contrast ratio, 1…21.
        static func contrastRatio(_ a: [CGFloat], _ b: [CGFloat]) -> CGFloat {
            let la = luminance(a), lb = luminance(b)
            let (hi, lo) = la >= lb ? (la, lb) : (lb, la)
            return (hi + 0.05) / (lo + 0.05)
        }

        /// Scales `base` toward black (light mode) or toward white (dark mode),
        /// stopping at the first step that clears `minimum`. `measure` receives a
        /// candidate and returns its contrast. Returns `base` untouched when it
        /// already passes, so colors that are fine today do not shift.
        private static func adjusted(_ base: [CGFloat],
                                     on scheme: ColorScheme,
                                     minimum: CGFloat,
                                     measure: ([CGFloat]) -> CGFloat) -> [CGFloat] {
            let steps = 200
            for step in 0...steps {
                let t = CGFloat(step) / CGFloat(steps)
                let candidate = scheme == .dark
                    ? base.map { $0 + (1 - $0) * t }
                    : base.map { $0 * (1 - t) }
                if measure(candidate) >= minimum { return candidate }
            }
            return scheme == .dark ? [1, 1, 1] : [0, 0, 0]
        }

        /// Text color guaranteed to clear WCAG AA (4,5:1) on a fill that keeps the
        /// original tint — only the text moves, the badge keeps its color.
        /// - Parameters:
        ///   - tint: color painted in the fill (unchanged).
        ///   - opacity: fill opacity over the surface.
        static func readableText(onTint tint: Color, fill opacity: CGFloat, on scheme: ColorScheme) -> Color {
            let base = rgb(tint)
            let backdrop = composite(base, rgb(worstSurface(scheme)), opacity)
            return color(adjusted(base, on: scheme, minimum: 4.5) { contrastRatio($0, backdrop) })
        }

        /// Variant of `tint` for `.bordered` buttons: the system paints the fill
        /// with ~15 % of the tint *and* draws the label in it, so both move
        /// together and the pair must clear 4,5:1. Apply it to `.tint(...)`.
        static func borderedTint(_ tint: Color, on scheme: ColorScheme) -> Color {
            let base = rgb(tint)
            let surface = rgb(worstSurface(scheme))
            return color(adjusted(base, on: scheme, minimum: 4.5) { candidate in
                contrastRatio(candidate, composite(candidate, surface, 0.15))
            })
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
