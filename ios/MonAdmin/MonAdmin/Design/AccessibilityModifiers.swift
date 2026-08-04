import SwiftUI

/// Applies the in-app "Taille du texte" setting (Réglages → Affichage).
///
/// Seniors often don't know the system-wide Dynamic Type setting exists, so the
/// app offers its own. It acts as a *floor*: it raises the effective Dynamic
/// Type size to at least the chosen level, but never shrinks text below the
/// system size a user may have already configured. All `appFont`/`l99*` text
/// styles scale through `@ScaledMetric`, so this single environment change
/// resizes the entire app.
struct AppFontScale: ViewModifier {
    @Environment(\.dynamicTypeSize) private var systemSize
    let setting: FontSizeSetting

    func body(content: Content) -> some View {
        if let minimum = setting.minimumTypeSize {
            content.dynamicTypeSize(max(systemSize, minimum))
        } else {
            content
        }
    }
}

extension View {
    func appFontScale(_ setting: FontSizeSetting) -> some View {
        modifier(AppFontScale(setting: setting))
    }
}
