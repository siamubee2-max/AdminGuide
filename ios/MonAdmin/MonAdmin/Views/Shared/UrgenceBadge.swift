import SwiftUI

struct UrgenceBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let level: UrgenceLevel

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: level.symbolName)
                .font(.system(size: 14, weight: .semibold))
            Text(level.label)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(level.color(colorScheme))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            level.color(colorScheme).opacity(0.13),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .accessibilityLabel("Urgence : \(level.label)")
    }
}
