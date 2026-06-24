import SwiftUI

struct UrgenceBadge: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    let level: UrgenceLevel

    private var label: String { level.localizedLabel(environment.settings.language) }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: level.symbolName)
                .appFont(14, weight: .semibold)
            Text(label)
                .appFont(14, weight: .semibold, design: .rounded)
        }
        .foregroundStyle(level.color(colorScheme))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            level.color(colorScheme).opacity(0.13),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .accessibilityLabel("\(L10n.t("urgence.label", language: environment.settings.language)) : \(label)")
    }
}
