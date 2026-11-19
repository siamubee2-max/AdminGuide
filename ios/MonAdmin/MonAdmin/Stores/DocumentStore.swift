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
                documents = Self.mergingLocalInsights(into: remote, from: documents + (loadCached() ?? []))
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
        history.log(.scan, title: L10n.t("history.doc_scanned"), description: document.titre, document: document)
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
            contenuBrut: result.contenuBrut,
            actions: result.actions,
            riskSignals: result.riskSignals,
            scamRisk: result.scamRisk,
            familySummary: result.familySummary
        )
        add(doc, history: history)
        return doc
    }

    /// Les colonnes distantes ne portent pas encore les champs « 6 questions »
    /// (actions, signaux de risque, résumé pour un proche). Au chargement, on les
    /// reprend du cache local par correspondance sur titre, organisme et date
    /// d'ajout, pour qu'une synchronisation ne les efface pas. À retirer quand
    /// le schéma distant les stockera.
    nonisolated static func mergingLocalInsights(into remote: [AdminDocument],
                                                 from local: [AdminDocument]) -> [AdminDocument] {
        func key(_ doc: AdminDocument) -> String { "\(doc.titre)|\(doc.organisme)|\(doc.dateAjout)" }
        var byKey: [String: AdminDocument] = [:]
        for doc in local where doc.hasInsights && byKey[key(doc)] == nil {
            byKey[key(doc)] = doc
        }
        return remote.map { doc in
            guard !doc.hasInsights, let source = byKey[key(doc)] else { return doc }
            var merged = doc
            merged.actions = source.actions
            merged.riskSignals = source.riskSignals
            merged.scamRisk = source.scamRisk
            merged.familySummary = source.familySummary
            return merged
        }
    }

    func remove(id: Int64) {
        documents.removeAll { $0.id == id }
        saveCached()
        Task { try? await SupabaseRESTClient.shared.deleteDocument(id: id) }
    }

    func document(id: Int64) -> AdminDocument? {
        documents.first { $0.id == id }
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
        documents = Self.mergingLocalInsights(into: remote, from: documents)
        saveCached()
    }
}
