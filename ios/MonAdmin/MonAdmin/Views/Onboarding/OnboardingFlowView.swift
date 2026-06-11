import SwiftUI

struct OnboardingFlowView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            OnboardingChoiceView { route in
                path.append(route)
            }
            .navigationDestination(for: OnboardingRoute.self) { route in
                switch route {
                case .choice:
                    OnboardingChoiceView { path.append($0) }
                case .senior:
                    OnboardingSeniorView()
                case .helper:
                    OnboardingHelperView()
                case .seniorCode:
                    OnboardingSeniorCodeView()
                }
            }
        }
        .preferredColorScheme(environment.colorScheme)
    }
}
