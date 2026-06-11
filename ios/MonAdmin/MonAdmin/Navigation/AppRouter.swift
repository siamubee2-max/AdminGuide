import SwiftUI

enum AppSheet: Identifiable, Hashable {
    case settings
    case vocal
    case premium
    case dashboard
    case history
    case family
    case result(AdminDocument)
    case analysis(AIService.AnalysisResult, imagePath: String?)
    case confidentialite
    case cgu
    case faq
    case proB2B
    case confiance
    case franceConnect
    case communaute
    case article(String)

    var id: String {
        switch self {
        case .settings: "settings"
        case .vocal: "vocal"
        case .premium: "premium"
        case .dashboard: "dashboard"
        case .history: "history"
        case .family: "family"
        case .result(let d): "result-\(d.id)"
        case .analysis(let r, _): "analysis-\(r.titre)"
        case .confidentialite: "privacy"
        case .cgu: "cgu"
        case .faq: "faq"
        case .proB2B: "b2b"
        case .confiance: "trust"
        case .franceConnect: "fc"
        case .communaute: "community"
        case .article(let id): "article-\(id)"
        }
    }
}

enum OnboardingRoute: Hashable {
    case choice
    case senior
    case helper
    case seniorCode
}

enum MainTab: Int, Hashable, Sendable {
    case home = 0
    case scanner = 1
    case documents = 2
}

@MainActor
@Observable
final class AppRouter {
    var sheet: AppSheet?
    var selectedTab: MainTab = .home
    var onboardingPath = NavigationPath()

    func present(_ sheet: AppSheet) {
        self.sheet = sheet
    }

    func dismissSheet() {
        sheet = nil
    }
}
