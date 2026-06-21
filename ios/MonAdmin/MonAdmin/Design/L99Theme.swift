import SwiftUI

/// Design tokens L99 — accessible, senior-friendly, alignés ui-ux-pro-max MonAdmin.
enum L99Theme {
    enum Colors {
        static let primary = Color(hex: 0x0891B2)
        static let accent = Color(hex: 0x059669)
        static let backgroundLight = Color(hex: 0xECFEFF)
        static let backgroundDark = Color(hex: 0x0F172A)
        static let foregroundLight = Color(hex: 0x164E63)
        static let foregroundDark = Color(hex: 0xECFEFF)
        static let muted = Color(hex: 0xE8F1F6)
        static let destructive = Color(hex: 0xDC2626)

        static func background(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? backgroundDark : backgroundLight
        }

        static func foreground(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? foregroundDark : foregroundLight
        }

        static func secondaryText(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color(hex: 0x94A3B8) : Color(hex: 0x475569)
        }
    }

    enum Typography {
        static let bodyMin: CGFloat = 16
        static let ctaHeight: CGFloat = 72
        static let iconTab: CGFloat = 24

        static func scaled(_ base: CGFloat, multiplier: CGFloat) -> CGFloat {
            max(bodyMin, base * multiplier)
        }
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let section: CGFloat = 48
    }

    enum Radius {
        static let card: CGFloat = 24
        static let button: CGFloat = 20
        static let pill: CGFloat = 999
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

/// A system font that scales with Dynamic Type, anchored to a text style.
///
/// Use `.appFont(...)` instead of `.font(.system(size:))` so text grows when a
/// user enables Larger Text — essential for our senior audience. `@ScaledMetric`
/// scales the base point size relative to the chosen text style.
struct ScaledSystemFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    init(size: CGFloat,
         weight: Font.Weight = .regular,
         design: Font.Design = .default,
         relativeTo textStyle: Font.TextStyle = .body) {
        self._size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    /// Dynamic-Type-aware replacement for `.font(.system(size:weight:design:))`.
    func appFont(_ size: CGFloat,
                 weight: Font.Weight = .regular,
                 design: Font.Design = .default,
                 relativeTo textStyle: Font.TextStyle = .body) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design, relativeTo: textStyle))
    }
}

struct L99Font: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight) {
        self._size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: weight, design: .rounded))
            .foregroundStyle(L99Theme.Colors.foreground(colorScheme))
    }
}

extension View {
    func l99Title(_ size: CGFloat = 30) -> some View {
        modifier(L99Font(size: size, weight: .bold))
    }

    func l99Body(_ size: CGFloat = L99Theme.Typography.bodyMin) -> some View {
        modifier(L99Font(size: max(L99Theme.Typography.bodyMin, size), weight: .regular))
    }

    func l99Label(_ size: CGFloat = 18) -> some View {
        modifier(L99Font(size: size, weight: .semibold))
    }
}
