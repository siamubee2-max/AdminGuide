import Foundation

@MainActor
@Observable
final class FamilyStore {
    private(set) var members: [FamilyMember] = []
    private(set) var isLoading = false
    private(set) var documentShares: [String: SharedDocument] = [:]

    func load() async {
        isLoading = true
        defer { isLoading = false }
        if let remote = try? await SupabaseRESTClient.shared.fetchFamilyMembers() {
            members = remote
            saveLocal()
        } else {
            loadLocal()
        }
        loadShares()
    }

    func add(_ member: FamilyMember) {
        members.append(member)
        saveLocal()
        Task { try? await SupabaseRESTClient.shared.upsertFamilyMember(member) }
    }

    func remove(id: String) {
        members.removeAll { $0.id == id }
        saveLocal()
        Task { try? await SupabaseRESTClient.shared.deleteFamilyMember(id: id) }
    }

    /// Wipe all in-memory family members + shares and their local storage
    /// (App Store 5.1.1). Server rows are deleted separately by `DataResetService`.
    func reset() {
        members = []
        documentShares = [:]
        UserDefaults.standard.removeObject(forKey: "l99.family")
        UserDefaults.standard.removeObject(forKey: "l99.shares")
    }

    func shareDocument(_ documentID: Int64, documentTitle: String, with memberIDs: [String], message: String? = nil) {
        let shared = SharedDocument(
            documentID: documentID,
            sharedWith: memberIDs,
            sharedAt: AdminDocument.todayString(),
            message: message,
            notified: false
        )
        documentShares[String(documentID)] = shared
        saveShares()
    }

    func getShares(for documentID: Int64) -> SharedDocument? {
        documentShares[String(documentID)]
    }

    private func saveLocal() {
        guard let data = try? JSONEncoder().encode(members) else { return }
        UserDefaults.standard.set(data, forKey: "l99.family")
    }

    private func loadLocal() {
        guard let data = UserDefaults.standard.data(forKey: "l99.family"),
              let decoded = try? JSONDecoder().decode([FamilyMember].self, from: data) else { return }
        members = decoded
    }

    private func saveShares() {
        guard let data = try? JSONEncoder().encode(documentShares) else { return }
        UserDefaults.standard.set(data, forKey: "l99.shares")
    }

    private func loadShares() {
        guard let data = UserDefaults.standard.data(forKey: "l99.shares"),
              let decoded = try? JSONDecoder().decode([String: SharedDocument].self, from: data) else { return }
        documentShares = decoded
    }
}
