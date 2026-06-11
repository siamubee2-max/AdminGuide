import SwiftUI

/// Liquid Glass iOS 26 avec repli Material sur versions antérieures.
enum L99Glass {
    static func card<S: Shape>(
        tint: Color? = nil,
        interactive: Bool = false,
        in shape: S
    ) -> some ViewModifier {
        L99GlassModifier(tint: tint, interactive: interactive, shape: shape)
    }
}

private struct L99GlassModifier<S: Shape>: ViewModifier {
    let tint: Color?
    let interactive: Bool
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(glassConfiguration, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.25), lineWidth: 1))
        }
    }

    @available(iOS 26.0, *)
    private var glassConfiguration: Glass {
        var base: Glass = .regular
        if let tint {
            base = base.tint(tint)
        }
        if interactive {
            base = base.interactive()
        }
        return base
    }
}

extension View {
    func l99GlassCard(
        cornerRadius: CGFloat = L99Theme.Radius.card,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(L99Glass.card(tint: tint, interactive: interactive, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
    }

    @ViewBuilder
    func l99GlassContainer(spacing: CGFloat = 24, @ViewBuilder content: () -> some View) -> some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing, content: content)
        } else {
            content()
        }
    }
}
