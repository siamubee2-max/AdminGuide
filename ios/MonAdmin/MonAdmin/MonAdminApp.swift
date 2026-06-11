import SwiftUI

@main
struct MonAdminApp: App {
    @State private var environment = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .tint(L99Theme.Colors.primary)
        }
    }
}
