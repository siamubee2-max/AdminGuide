import AppIntents
import SwiftUI

/// Bridges App Intents (which run outside the SwiftUI view tree) to the app's
/// navigation. An intent sets `pending`; `RootView` observes it and drives the
/// `AppRouter` — both on cold launch (`.task`) and warm foreground (`.onChange`).
@MainActor
@Observable
final class IntentBridge {
    static let shared = IntentBridge()
    private init() {}
    var pending: IntentAction?
}

enum IntentAction: Equatable, Sendable {
    case scan
    case lastDocument
}

// MARK: - Intents

/// "Analyser un courrier" — opens the app on the scanner tab.
struct ScanLetterIntent: AppIntent {
    static let title: LocalizedStringResource = "Analyser un courrier"
    static let description = IntentDescription("Ouvre le scanner pour analyser un courrier administratif.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentBridge.shared.pending = .scan
        return .result()
    }
}

/// "Lire mon dernier document" — opens the most recently scanned document.
struct ReadLastDocumentIntent: AppIntent {
    static let title: LocalizedStringResource = "Lire mon dernier document"
    static let description = IntentDescription("Ouvre le dernier document analysé.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentBridge.shared.pending = .lastDocument
        return .result()
    }
}

// MARK: - Siri / Shortcuts phrases

struct MonAdminShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ScanLetterIntent(),
            phrases: [
                "Analyser un courrier avec \(.applicationName)",
                "Scanner un document avec \(.applicationName)",
                "Analyse un courrier dans \(.applicationName)"
            ],
            shortTitle: "Analyser un courrier",
            systemImageName: "doc.text.viewfinder"
        )
        AppShortcut(
            intent: ReadLastDocumentIntent(),
            phrases: [
                "Lire mon dernier document dans \(.applicationName)",
                "Lis mon dernier courrier avec \(.applicationName)"
            ],
            shortTitle: "Dernier document",
            systemImageName: "doc.text.fill"
        )
    }
}
