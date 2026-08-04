import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        Group {
            // InkTheme reads the high-contrast flag statically, so force a tree
            // rebuild when it flips — identity change is what re-resolves colors.
            // Kept on the inner views (not the whole chain) so `.task` below
            // doesn't restart and re-run bootstrap on toggle.
            if environment.settings.onboardingComplete {
                MainTabView()
                    .id(environment.settings.contrasteEleve)
            } else {
                OnboardingFlowView()
                    .id(environment.settings.contrasteEleve)
            }
        }
        .appFontScale(environment.settings.fontSize)
        .task {
            await environment.bootstrap()
            // Apply any intent fired before launch (cold start from Siri/Shortcuts).
            applyPendingIntent(IntentBridge.shared.pending)
        }
        // Apply intents fired while the app is already running (warm foreground).
        .onChange(of: IntentBridge.shared.pending) { _, action in
            applyPendingIntent(action)
        }
        .sheet(item: Bindable(environment.router).sheet) { sheet in
            SheetHost(sheet: sheet)
                .environment(environment)
        }
    }

    private func applyPendingIntent(_ action: IntentAction?) {
        guard let action else { return }
        switch action {
        case .scan:
            environment.router.dismissSheet()
            environment.router.selectedTab = .scanner
        case .lastDocument:
            if let latest = environment.documents.documents.first {
                environment.router.present(.result(latest))
            }
        }
        IntentBridge.shared.pending = nil   // consume so it fires once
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
        // Sheets are separate presentation trees: re-apply the app-wide
        // accessibility text floor alongside the color scheme.
        .appFontScale(environment.settings.fontSize)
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
