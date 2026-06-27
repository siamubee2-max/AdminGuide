import SwiftUI

struct HistoryView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        List {
            if environment.history.actions.isEmpty {
                ContentUnavailableView(L10n.t("history.empty", language: environment.settings.language), systemImage: "clock")
            } else {
                ForEach(environment.history.actions) { action in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(action.title)
                            .appFont(17, weight: .semibold, design: .rounded)
                        if let description = action.description {
                            Text(description)
                                .appFont(15)
                                .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                        }
                        Text(relativeDate(action.timestamp))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle(L10n.t("history.title", language: environment.settings.language))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L10n.t("history.clear", language: environment.settings.language), role: .destructive) {
                    Task { await environment.history.clear() }
                }
            }
        }
        .refreshable { await environment.history.load() }
    }

    private func relativeDate(_ ms: Int64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
        return RelativeDateTimeFormatter().localizedString(for: date, relativeTo: .now)
    }
}
