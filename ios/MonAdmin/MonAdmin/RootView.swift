import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        Group {
            if environment.settings.onboardingComplete {
                MainTabView()
            } else {
                OnboardingFlowView()
            }
        }
        .task { await environment.bootstrap() }
        .sheet(item: Bindable(environment.router).sheet) { sheet in
            SheetHost(sheet: sheet)
                .environment(environment)
        }
    }
}

private struct SheetHost: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    let sheet: AppSheet

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.t("common.cancel", language: environment.settings.language)) {
                            dismiss()
                        }
                    }
                }
        }
        .preferredColorScheme(environment.colorScheme)
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .settings:
            SettingsView()
        case .vocal:
            VocalView()
        case .premium:
            PremiumView()
        case .dashboard:
            DashboardView()
        case .history:
            HistoryView()
        case .family:
            FamilyView()
        case .result(let doc):
            DocumentDetailView(document: doc)
        case .analysis(let result, let imagePath):
            AnalysisResultView(result: result, imagePath: imagePath)
        case .confidentialite:
            LegalWebView(page: .privacy)
        case .cgu:
            LegalWebView(page: .terms)
        case .faq:
            LegalWebView(page: .faq)
        case .proB2B:
            ProB2BView()
        case .confiance:
            ConfianceView()
        case .franceConnect:
            FranceConnectView()
        case .communaute:
            CommunauteView()
        case .article(let id):
            ArticleView(articleID: id)
        }
    }
}
