import SwiftUI

struct MainTabView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        TabView(selection: Bindable(environment.router).selectedTab) {
            Tab(L10n.t("home.greeting_morning", language: environment.settings.language), systemImage: "house.fill", value: MainTab.home) {
                HomeView()
            }
            Tab(L10n.t("scanner.title", language: environment.settings.language), systemImage: "camera.fill", value: MainTab.scanner) {
                ScannerView()
            }
            Tab(L10n.t("docs.title", language: environment.settings.language), systemImage: "folder.fill", value: MainTab.documents) {
                DocumentsView()
            }
        }
        .tabViewStyle(.tabBarOnly)
        .tabBarMinimizeBehavior(ScreenshotMode.isActive ? .never : .onScrollDown)
        .preferredColorScheme(environment.colorScheme)
    }
}
