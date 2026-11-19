import Foundation

/// Client REST PostgREST (aligné sur backend/db/schema.sql).
actor SupabaseRESTClient {
    static let shared = SupabaseRESTClient()

    private let session: URLSession
    private let baseURLProvider: @Sendable () -> URL?
    private let anonKeyProvider: @Sendable () -> String?
    private let tokenProvider: @Sendable () async throws -> String
    private let refreshProvider: @Sendable () async throws -> String
    private let decoder = JSONDecoder()

    /// Dependencies default to the app's real configuration but are injectable so
    /// the PostgREST pipeline (auth header, 401-retry, row decoding) can be tested
    /// offline with a stubbed `URLProtocol` session and a fake token provider.
    init(
        session: URLSession = .shared,
        baseURL: @escaping @Sendable @autoclosure () -> URL? = APIConfig.supabaseURL,
        anonKey: @escaping @Sendable @autoclosure () -> String? = APIConfig.supabaseAnonKey,
        token: @escaping @Sendable () async throws -> String = { try await SupabaseAuth.shared.validAccessToken() },
        refresh: @escaping @Sendable () async throws -> String = { try await SupabaseAuth.shared.forceRefresh() }
    ) {
        self.session = session
        self.baseURLProvider = baseURL
        self.anonKeyProvider = anonKey
        self.tokenProvider = token
        self.refreshProvider = refresh
    }

    private var isEnabled: Bool { baseURLProvider() != nil && anonKeyProvider() != nil }

    // MARK: - Documents

    func fetchDocuments() async throws -> [AdminDocument]? {
        guard isEnabled else { return nil }
        let rows: [DocumentRow] = try await get(
            table: "documents",
            query: "device_id=eq.\(encoded(DeviceIdentity.id()))&order=created_at.desc"
        )
        return rows.map { $0.toModel() }
    }

    func upsertDocument(_ doc: AdminDocument) async throws {
        guard isEnabled else { return }
        let row = DocumentRow.from(doc, deviceID: DeviceIdentity.id())
        try await post(table: "documents", body: [row], prefer: "resolution=merge-duplicates")
    }

    func deleteDocument(id: Int64) async throws {
        guard isEnabled else { return }
        try await delete(
            table: "documents",
            query: "id=eq.\(id)&device_id=eq.\(encoded(DeviceIdentity.id()))"
        )
    }

    // MARK: - History

    func fetchHistory() async throws -> [HistoryAction]? {
        guard isEnabled else { return nil }
        let rows: [HistoryRow] = try await get(
            table: "history_actions",
            query: "device_id=eq.\(encoded(DeviceIdentity.id()))&order=timestamp.desc&limit=500"
        )
        return rows.map { $0.toModel() }
    }

    func insertHistory(_ action: HistoryAction) async throws {
        guard isEnabled else { return }
        let row = HistoryRow.from(action, deviceID: DeviceIdentity.id())
        try await post(table: "history_actions", body: [row])
    }

    func clearHistory() async throws {
        guard isEnabled else { return }
        try await delete(
            table: "history_actions",
            query: "device_id=eq.\(encoded(DeviceIdentity.id()))"
        )
    }

    // MARK: - Family

    func fetchFamilyMembers() async throws -> [FamilyMember]? {
        guard isEnabled else { return nil }
        let rows: [FamilyRow] = try await get(
            table: "family_members",
            query: "device_id=eq.\(encoded(DeviceIdentity.id()))&order=created_at.asc"
        )
        return rows.map { $0.toModel() }
    }

    func upsertFamilyMember(_ member: FamilyMember) async throws {
        guard isEnabled else { return }
        let row = FamilyRow.from(member, deviceID: DeviceIdentity.id())
        try await post(table: "family_members", body: [row], prefer: "resolution=merge-duplicates")
    }

    func deleteFamilyMember(id: String) async throws {
        guard isEnabled else { return }
        try await delete(
            table: "family_members",
            query: "id=eq.\(encoded(id))&device_id=eq.\(encoded(DeviceIdentity.id()))"
        )
    }

    // MARK: - Settings

    func fetchSettingsJSON() async throws -> Data? {
        guard isEnabled else { return nil }
        let rows: [SettingsDataRow] = try await get(
            table: "settings",
            query: "device_id=eq.\(encoded(DeviceIdentity.id()))&select=data"
        )
        guard let snapshot = rows.first?.data else { return nil }
        return try JSONEncoder().encode(snapshot)
    }

    func saveSettingsJSON(_ data: Data) async throws {
        guard isEnabled else { return }
        let snapshot = try JSONDecoder().decode(SettingsSnapshot.self, from: data)
        let row = SettingsDataRow(device_id: DeviceIdentity.id(), data: snapshot)
        try await post(table: "settings", body: [row], prefer: "resolution=merge-duplicates")
    }

    // MARK: - Usage (server-authoritative free-tier scans)

    /// Atomically consume one free-tier scan server-side. Returns the remaining
    /// scans after consuming, or a negative value when the monthly limit is
    /// reached. Returns nil when Supabase isn't configured (caller falls back to
    /// the local counter).
    func consumeScan() async throws -> Int? {
        guard isEnabled else { return nil }
        return try await rpcScalarInt(function: "consume_scan")
    }

    /// Remaining free-tier scans for display, without consuming. nil when
    /// Supabase isn't configured.
    func scanRemaining() async throws -> Int? {
        guard isEnabled else { return nil }
        return try await rpcScalarInt(function: "scan_remaining")
    }

    // MARK: - HTTP helpers

    /// Calls a PostgREST RPC that returns a scalar integer (e.g. consume_scan).
    private func rpcScalarInt(function: String) async throws -> Int? {
        guard let base = baseURLProvider() else { throw SupabaseError.notConfigured }
        let url = base.appendingPathComponent("rest/v1/rpc/\(function)")
        let data = try await perform(url: url, method: "POST", body: Data("{}".utf8))
        // A scalar RPC returns a bare JSON number (e.g. `1`); parse leniently.
        let text = String(decoding: data, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Int(text)
    }

    private func get<T: Decodable>(table: String, query: String) async throws -> T {
        let data = try await perform(url: try restURL(table: table, query: query), method: "GET", body: nil)
        return try decoder.decode(T.self, from: data)
    }

    private func post<B: Encodable>(table: String, body: B, prefer: String? = nil) async throws {
        let encoded = try JSONEncoder().encode(body)
        _ = try await perform(url: try restURL(table: table, query: nil), method: "POST", body: encoded, prefer: prefer)
    }

    private func delete(table: String, query: String) async throws {
        _ = try await perform(url: try restURL(table: table, query: query), method: "DELETE", body: nil)
    }

    /// Sends an authenticated request, injecting a valid user JWT. Retries once
    /// on 401 with a freshly refreshed token.
    private func perform(url: URL, method: String, body: Data?, prefer: String? = nil) async throws -> Data {
        func makeRequest(_ token: String) -> URLRequest {
            var request = URLRequest(url: url)
            request.httpMethod = method
            applyHeaders(&request, token: token)
            if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
            if let body { request.httpBody = body }
            return request
        }

        let token = try await tokenProvider()
        var (data, response) = try await session.data(for: makeRequest(token))

        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            let fresh = try await refreshProvider()
            (data, response) = try await session.data(for: makeRequest(fresh))
        }

        try validate(response)
        return data
    }

    private func restURL(table: String, query: String?) throws -> URL {
        guard let base = baseURLProvider() else { throw SupabaseError.notConfigured }
        var components = URLComponents(url: base.appendingPathComponent("rest/v1/\(table)"), resolvingAgainstBaseURL: false)!
        if let query, !query.isEmpty {
            components.percentEncodedQuery = query
        }
        guard let url = components.url else { throw SupabaseError.invalidURL }
        return url
    }

    private func applyHeaders(_ request: inout URLRequest, token: String) {
        if let key = anonKeyProvider() {
            request.setValue(key, forHTTPHeaderField: "apikey")
        }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }

    private func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw SupabaseError.invalidResponse }
        guard (200 ..< 300).contains(http.statusCode) else {
            throw SupabaseError.httpStatus(http.statusCode)
        }
    }

    private func encoded(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
    }

    enum SupabaseError: Error {
        case notConfigured
        case invalidURL
        case invalidResponse
        case httpStatus(Int)
    }
}

// MARK: - Row DTOs

private struct DocumentRow: Codable {
    let id: Int64?
    let device_id: String
    let type: String
    let organisme: String
    let titre: String
    let urgence: String
    let urgence_label: String
    let urgence_icon: String?
    let montant: String?
    let date_limite: String?
    let explication: String
    let action: String
    let categorie: String
    let image_uri: String?
    let date_ajout: String
    let contenu_brut: String?
    // "6 questions" insights. Optional on purpose: Swift's synthesized encoder
    // uses encodeIfPresent for optionals, so a document without insights omits
    // these keys and still writes cleanly against a schema that predates
    // supabase/migrations/20261119_documents_insights.sql. A document that DOES
    // carry them needs that migration applied first, or PostgREST rejects the
    // unknown columns and the save fails.
    let actions: [String]?
    let risk_signals: [String]?
    let scam_risk: String?
    let family_summary: String?

    func toModel() -> AdminDocument {
        AdminDocument(
            id: id ?? AdminDocument.nextLocalID(),
            type: type,
            organisme: organisme,
            titre: titre,
            urgence: UrgenceLevel(rawValue: urgence) ?? .vert,
            urgenceLabel: urgence_label,
            montant: montant,
            dateLimite: date_limite,
            explication: explication,
            action: action,
            categorie: DocumentCategory(rawValue: categorie) ?? .tous,
            imagePath: image_uri,
            dateAjout: date_ajout,
            contenuBrut: contenu_brut,
            actions: actions?.compactMap(DocumentAction.init(rawValue:)),
            riskSignals: risk_signals,
            // An unknown level decodes to nil = "not evaluated", never to
            // `.aucun`: silence must not be mistaken for "no risk".
            scamRisk: scam_risk.flatMap(ScamRiskLevel.init(rawValue:)),
            familySummary: family_summary
        )
    }

    static func from(_ doc: AdminDocument, deviceID: String) -> DocumentRow {
        DocumentRow(
            id: doc.id > 0 ? doc.id : nil,
            device_id: deviceID,
            type: doc.type,
            organisme: doc.organisme,
            titre: doc.titre,
            urgence: doc.urgence.rawValue,
            urgence_label: doc.urgenceLabel,
            urgence_icon: doc.urgence.symbolName,
            montant: doc.montant,
            date_limite: doc.dateLimite,
            explication: doc.explication,
            action: doc.action,
            categorie: doc.categorie.rawValue,
            image_uri: doc.imagePath,
            date_ajout: doc.dateAjout,
            contenu_brut: doc.contenuBrut,
            actions: doc.actions?.map(\.rawValue),
            risk_signals: doc.riskSignals,
            scam_risk: doc.scamRisk?.rawValue,
            family_summary: doc.familySummary
        )
    }
}

private struct HistoryRow: Codable {
    let id: String
    let device_id: String
    let type: String
    let timestamp: Int64
    let title: String
    let description: String?
    let document_id: String?
    let document_title: String?

    func toModel() -> HistoryAction {
        HistoryAction(
            id: id,
            type: HistoryActionType(rawValue: type) ?? .view,
            timestamp: timestamp,
            title: title,
            description: description,
            documentID: document_id,
            documentTitle: document_title
        )
    }

    static func from(_ action: HistoryAction, deviceID: String) -> HistoryRow {
        HistoryRow(
            id: action.id,
            device_id: deviceID,
            type: action.type.rawValue,
            timestamp: action.timestamp,
            title: action.title,
            description: action.description,
            document_id: action.documentID,
            document_title: action.documentTitle
        )
    }
}

private struct FamilyRow: Codable {
    let id: String
    let device_id: String
    let prenom: String
    let nom: String?
    let telephone: String?
    let email: String?
    let avatar: String
    let role: String
    let date_ajout: String
    let dernier_acces: String?
    let notifications_actives: Bool

    func toModel() -> FamilyMember {
        FamilyMember(
            id: id,
            prenom: prenom,
            nom: nom,
            telephone: telephone,
            email: email,
            avatarSymbol: avatar.isEmpty ? "person.fill" : avatar,
            role: FamilyRole(rawValue: role) ?? .viewer,
            dateAjout: date_ajout,
            dernierAcces: dernier_acces,
            notificationsActives: notifications_actives
        )
    }

    static func from(_ m: FamilyMember, deviceID: String) -> FamilyRow {
        FamilyRow(
            id: m.id,
            device_id: deviceID,
            prenom: m.prenom,
            nom: m.nom,
            telephone: m.telephone,
            email: m.email,
            avatar: m.avatarSymbol,
            role: m.role.rawValue,
            date_ajout: m.dateAjout,
            dernier_acces: m.dernierAcces,
            notifications_actives: m.notificationsActives
        )
    }
}

private struct SettingsDataRow: Codable {
    let device_id: String
    let data: SettingsSnapshot
}
