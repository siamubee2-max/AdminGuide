import Foundation

@MainActor
@Observable
final class DocumentStore {
    private(set) var documents: [AdminDocument] = []
    private(set) var isLoading = false
    private(set) var lastSyncError: String?

    var urgentCount: Int { documents.filter { $0.urgence == .rouge }.count }

    func load(language: AppLanguage = .fr) async {
        isLoading = true
        defer { isLoading = false }
        do {
            if let remote = try await SupabaseRESTClient.shared.fetchDocuments(), !remote.isEmpty {
                documents = remote
            } else if documents.isEmpty {
                documents = loadCached() ?? AdminDocument.samples(for: language)
            }
            lastSyncError = nil
            saveCached()
        } catch {
            lastSyncError = error.localizedDescription
            if documents.isEmpty {
                documents = loadCached() ?? AdminDocument.samples(for: language)
            }
        }
    }

    func add(_ document: AdminDocument, history: HistoryStore) {
        documents.insert(document, at: 0)
        saveCached()
        history.log(.scan, title: "Document scanné", description: document.titre, document: document)
        Task {
            do {
                try await SupabaseRESTClient.shared.upsertDocument(document)
                if document.id < 0 {
                    await reloadAfterRemoteSave()
                }
            } catch {
                lastSyncError = error.localizedDescription
            }
        }
    }

    func addFromAnalysis(_ result: AIService.AnalysisResult, imagePath: String?, history: HistoryStore) -> AdminDocument {
        let doc = AdminDocument(
            type: result.type,
            organisme: result.organisme,
            titre: result.titre,
            urgence: result.urgence,
            urgenceLabel: result.urgenceLabel,
            montant: result.montant,
            dateLimite: result.dateLimite,
            explication: result.explication,
            action: result.action,
            categorie: result.categorie,
            imagePath: imagePath,
            contenuBrut: result.contenuBrut
        )
        add(doc, history: history)
        return doc
    }

    func remove(id: Int64) {
        documents.removeAll { $0.id == id }
        saveCached()
        Task { try? await SupabaseRESTClient.shared.deleteDocument(id: id) }
    }

    func document(id: Int64) -> AdminDocument? {
        documents.first { $0.id == id }
    }

    /// Wipe all in-memory documents and the on-disk cache (App Store 5.1.1).
    /// Server rows are deleted separately by `DataResetService`.
    func reset() {
        documents = []
        lastSyncError = nil
        try? FileManager.default.removeItem(at: cacheURL())
    }

    /// Données d’exemple pour captures simulateur / tests UI.
    func useSampleDocumentsIfEmpty(language: AppLanguage = .fr) {
        guard documents.isEmpty else { return }
        documents = AdminDocument.samples(for: language)
        saveCached()
    }

    private func cacheURL() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("l99-documents.json")
    }

    private func saveCached() {
        guard let data = try? JSONEncoder().encode(documents) else { return }
        try? data.write(to: cacheURL(), options: .atomic)
    }

    private func loadCached() -> [AdminDocument]? {
        guard let data = try? Data(contentsOf: cacheURL()) else { return nil }
        return try? JSONDecoder().decode([AdminDocument].self, from: data)
    }

    /// Après insert Supabase (sans id local), recharge pour récupérer les id serveur.
    private func reloadAfterRemoteSave() async {
        guard let remote = try? await SupabaseRESTClient.shared.fetchDocuments() else { return }
        documents = remote
        saveCached()
    }
}
