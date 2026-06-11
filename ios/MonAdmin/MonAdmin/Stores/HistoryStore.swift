import Foundation

@MainActor
@Observable
final class HistoryStore {
    private(set) var actions: [HistoryAction] = []
    private let maxCount = 500

    func load() async {
        if let remote = try? await SupabaseRESTClient.shared.fetchHistory() {
            actions = remote
            saveLocal()
            return
        }
        loadLocal()
    }

    func log(
        _ type: HistoryActionType,
        title: String,
        description: String? = nil,
        document: AdminDocument? = nil
    ) {
        let action = HistoryAction(
            type: type,
            title: title,
            description: description,
            documentID: document.map { String($0.id) },
            documentTitle: document?.titre
        )
        actions.insert(action, at: 0)
        if actions.count > maxCount { actions = Array(actions.prefix(maxCount)) }
        saveLocal()
        Task { try? await SupabaseRESTClient.shared.insertHistory(action) }
    }

    func clear() async {
        actions = []
        saveLocal()
        try? await SupabaseRESTClient.shared.clearHistory()
    }

    private func saveLocal() {
        guard let data = try? JSONEncoder().encode(actions) else { return }
        UserDefaults.standard.set(data, forKey: "l99.history")
    }

    private func loadLocal() {
        guard let data = UserDefaults.standard.data(forKey: "l99.history"),
              let decoded = try? JSONDecoder().decode([HistoryAction].self, from: data) else { return }
        actions = decoded
    }
}
