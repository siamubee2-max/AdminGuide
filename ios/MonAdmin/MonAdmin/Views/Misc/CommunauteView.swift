import SwiftUI

/// Editorial guides ("Conseils & guides"). Presented as a sheet; article
/// detail is pushed inside the sheet's own NavigationStack via
/// `navigationDestination`, so no extra AppSheet route is needed.
struct CommunauteView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    private var lang: AppLanguage { environment.settings.language }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InkTheme.Spacing.md) {
                Text(L10n.t("community.subtitle", language: lang))
                    .appFont(16)
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))

                ForEach(EditorialContent.articles(lang)) { article in
                    NavigationLink(value: article.id) {
                        articleRow(article)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(InkTheme.Spacing.lg)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("community.title", language: lang))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: String.self) { id in
            ArticleView(articleID: id)
        }
    }

    private func articleRow(_ article: EditorialArticle) -> some View {
        HStack(spacing: InkTheme.Spacing.md) {
            Image(systemName: article.symbol)
                .appFont(20)
                .foregroundStyle(InkTheme.Colors.accent)
                .frame(width: 46, height: 46)
                .background(InkTheme.Colors.accentTint, in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(article.title)
                    .appFont(17, weight: .semibold)
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    .multilineTextAlignment(.leading)
                Text(article.summary)
                    .appFont(15)
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .appFont(16, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.tertiaryText)
                .accessibilityHidden(true)
        }
        .padding(InkTheme.Spacing.md)
        .frame(minHeight: 72)
        .inkCard()
    }
}

struct ArticleView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    let articleID: String

    private var lang: AppLanguage { environment.settings.language }

    var body: some View {
        if let article = EditorialContent.article(id: articleID, language: lang) {
            ScrollView {
                VStack(alignment: .leading, spacing: InkTheme.Spacing.lg) {
                    VStack(alignment: .leading, spacing: InkTheme.Spacing.sm) {
                        Image(systemName: article.symbol)
                            .appFont(26)
                            .foregroundStyle(InkTheme.Colors.accent)
                            .frame(width: 56, height: 56)
                            .background(InkTheme.Colors.accentTint, in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
                            .accessibilityHidden(true)
                        Text(article.title)
                            .appFont(26, weight: .bold, relativeTo: .title)
                            .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                            .accessibilityAddTraits(.isHeader)
                        Text(article.summary)
                            .appFont(17)
                            .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                    }

                    ForEach(Array(article.blocks.enumerated()), id: \.offset) { _, block in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(block.heading)
                                .appFont(18, weight: .semibold)
                                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                                .accessibilityAddTraits(.isHeader)
                            Text(block.body)
                                .appFont(17)
                                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                                .lineSpacing(3)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(InkTheme.Spacing.lg)
                        .inkCard()
                    }
                }
                .padding(InkTheme.Spacing.lg)
            }
            .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
            .navigationTitle(L10n.t("community.article", language: lang))
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ContentUnavailableView(
                L10n.t("community.coming", language: lang),
                systemImage: "doc.text"
            )
        }
    }
}
