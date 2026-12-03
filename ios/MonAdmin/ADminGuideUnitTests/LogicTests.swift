import XCTest
@testable import MonAdmin

// UserDefaults is documented as thread-safe; tell the Swift 6 region checker so a
// shared suite can be passed into the SupabaseAuth actor and inspected in tests.
extension UserDefaults: @retroactive @unchecked Sendable {}

/// Unit tests for the app's pure logic — the parts that UI tests can't exercise
/// deterministically (voice-command parsing runs without the speech engine,
/// response-template generation, AI result decoding, and the usage quota maths).
final class LogicTests: XCTestCase {

    // MARK: VoiceCommandProcessor

    func testVoiceCommand_scanner() {
        let r = VoiceCommandProcessor.process(transcription: "Je veux scanner un courrier",
                                              documentsCount: 0, language: .fr)
        XCTAssertEqual(r.intention, "scanner")
        if case .openScanner = r.navigation {} else { XCTFail("attendu .openScanner, eu \(String(describing: r.navigation))") }
    }

    func testVoiceCommand_readLastWithDocuments() {
        let r = VoiceCommandProcessor.process(transcription: "Lis-moi le dernier courrier",
                                              documentsCount: 3, language: .fr)
        XCTAssertEqual(r.intention, "read")
        if case .openLastDocument = r.navigation {} else { XCTFail("attendu .openLastDocument") }
    }

    func testVoiceCommand_readLastWithoutDocumentsIsUnknown() {
        // The read branch requires documentsCount > 0; with none it falls through.
        let r = VoiceCommandProcessor.process(transcription: "Lis le dernier",
                                              documentsCount: 0, language: .fr)
        XCTAssertEqual(r.intention, "unknown")
        XCTAssertNil(r.navigation)
    }

    func testVoiceCommand_help() {
        let r = VoiceCommandProcessor.process(transcription: "J'ai besoin d'aide",
                                              documentsCount: 0, language: .fr)
        XCTAssertEqual(r.intention, "help")
        XCTAssertNil(r.navigation)
    }

    func testVoiceCommand_unknown() {
        let r = VoiceCommandProcessor.process(transcription: "blablabla",
                                              documentsCount: 0, language: .fr)
        XCTAssertEqual(r.intention, "unknown")
    }

    // MARK: ResponseTemplate

    func testResponseTemplatesGenerateAllSix() {
        let doc = Self.sampleDocument()
        var user = UserProfile.default
        user.prenom = "Marie"
        user.nom = "Curie"
        let templates = ResponseTemplate.generate(for: doc, user: user, language: .fr)
        XCTAssertEqual(templates.count, 6, "6 modèles attendus")
        XCTAssertEqual(Set(templates.map(\.id)),
                       ["accept", "refuse", "info", "confirm", "delay", "complaint"])
        // The closing formula carries the user's full name.
        XCTAssertTrue(templates.allSatisfy { $0.body.contains("Marie Curie") },
                      "Le nom complet doit apparaître dans chaque corps")
    }

    func testResponseTemplateFallsBackToFirstNameWhenNoSurname() {
        let doc = Self.sampleDocument()
        var user = UserProfile.default
        user.prenom = "Marie"
        user.nom = ""
        let templates = ResponseTemplate.generate(for: doc, user: user, language: .fr)
        // With no surname the closing uses just the first name.
        XCTAssertTrue(templates[0].body.contains("Marie"))
    }

    // MARK: AnalysisResult decoding

    func testAnalysisResultDecodesWithUnknownEnumsFallingBack() throws {
        let json = """
        {
          "type": "Facture", "organisme": "EDF", "titre": "Facture",
          "categorie": "inconnue", "urgence": "violet",
          "explication": "exp", "action": "act"
        }
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(AIService.AnalysisResult.self, from: json)
        XCTAssertEqual(result.categorie, .tous, "Catégorie inconnue → .tous")
        XCTAssertEqual(result.urgence, .vert, "Urgence inconnue → .vert")
        XCTAssertNil(result.montant, "Champ optionnel absent → nil")
        XCTAssertEqual(result.urgenceLabel, UrgenceLevel.vert.label,
                       "urgenceLabel absent → dérivé de l'urgence")
    }

    // MARK: Champs « 6 questions »

    func testAnalysisResultDecodesInsights() throws {
        let json = """
        {
          "type": "Facture", "organisme": "EDF", "titre": "Facture",
          "categorie": "energie", "urgence": "rouge",
          "explication": "exp", "action": "act",
          "actions": ["verifier_arnaque", "inconnu", "payer"],
          "niveauRisque": "eleve",
          "signauxRisque": ["Paiement par carte cadeau"],
          "resumeProche": "Facture à vérifier."
        }
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(AIService.AnalysisResult.self, from: json)
        XCTAssertEqual(result.actions, [.verifierArnaque, .payer], "Code inconnu ignoré, ordre conservé")
        XCTAssertEqual(result.scamRisk, .eleve)
        XCTAssertEqual(result.riskSignals, ["Paiement par carte cadeau"])
        XCTAssertEqual(result.familySummary, "Facture à vérifier.")
    }

    func testAnalysisResultWithoutInsightsKeepsThemNil() throws {
        let json = """
        {
          "type": "Facture", "organisme": "EDF", "titre": "Facture",
          "categorie": "energie", "urgence": "vert",
          "explication": "exp", "action": "act"
        }
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(AIService.AnalysisResult.self, from: json)
        XCTAssertNil(result.actions)
        XCTAssertNil(result.scamRisk, "Non évalué reste nil, jamais « aucun »")
        XCTAssertNil(result.riskSignals)
        XCTAssertNil(result.familySummary)
    }

    func testUnknownRiskLevelDecodesToNil() throws {
        let json = """
        {
          "type": "Facture", "organisme": "EDF", "titre": "Facture",
          "categorie": "energie", "urgence": "vert",
          "explication": "exp", "action": "act", "niveauRisque": "critique"
        }
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(AIService.AnalysisResult.self, from: json)
        XCTAssertNil(result.scamRisk)
    }

    func testEveryDocumentActionHasFrenchLabel() {
        for action in DocumentAction.allCases {
            let key = "action.\(action.rawValue)"
            XCTAssertNotEqual(L10n.t(key, language: .fr), key, "Clé de traduction manquante : \(key)")
        }
    }

    func testMergingLocalInsightsRestoresFieldsLostByRemote() {
        var local = Self.sampleDocument()
        local.scamRisk = .eleve
        local.actions = [.verifierArnaque]
        local.riskSignals = ["Carte cadeau"]
        local.familySummary = "Résumé"
        var remote = Self.sampleDocument()
        remote.id = 42  // l'id serveur remplace l'id local
        let merged = DocumentStore.mergingLocalInsights(into: [remote], from: [local])
        XCTAssertEqual(merged.first?.id, 42, "L'id serveur est conservé")
        XCTAssertEqual(merged.first?.scamRisk, .eleve)
        XCTAssertEqual(merged.first?.actions, [.verifierArnaque])
        XCTAssertEqual(merged.first?.riskSignals, ["Carte cadeau"])
        XCTAssertEqual(merged.first?.familySummary, "Résumé")
    }

    func testMergingLocalInsightsDoesNotOverrideRemoteValues() {
        var local = Self.sampleDocument()
        local.scamRisk = .eleve
        var remote = Self.sampleDocument()
        remote.scamRisk = .aucun
        let merged = DocumentStore.mergingLocalInsights(into: [remote], from: [local])
        XCTAssertEqual(merged.first?.scamRisk, .aucun, "Une valeur distante déjà présente gagne")
    }

    func testMergingLocalInsightsLeavesUnmatchedDocumentsAlone() {
        var local = Self.sampleDocument()
        local.scamRisk = .eleve
        var other = Self.sampleDocument()
        other.titre = "Autre document"
        let merged = DocumentStore.mergingLocalInsights(into: [other], from: [local])
        XCTAssertNil(merged.first?.scamRisk)
        XCTAssertFalse(merged.first?.hasInsights ?? true)
    }

    // MARK: UsageStore quota maths

    @MainActor
    func testUsageStoreFreeTierQuota() {
        let usage = UsageStore()
        // Pin the reset date to the current month so canScan() doesn't reset the counter.
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        usage.monthlyResetDate = f.string(from: Date())
        usage.scansThisMonth = 0
        XCTAssertTrue(usage.canScan(tier: .free))
        XCTAssertEqual(usage.scansRemaining(tier: .free), 2)
        usage.scansThisMonth = 2
        XCTAssertFalse(usage.canScan(tier: .free), "Quota gratuit épuisé")
        XCTAssertEqual(usage.scansRemaining(tier: .free), 0)
    }

    @MainActor
    func testUsageStorePremiumIsUnlimited() {
        let usage = UsageStore()
        usage.scansThisMonth = 999
        XCTAssertTrue(usage.canScan(tier: .family))
        XCTAssertNil(usage.scansRemaining(tier: .family), "Premium → pas de limite affichée")
    }

    // MARK: L10n

    func testLocalizationLookupAndFallback() {
        XCTAssertEqual(L10n.t("common.cancel", language: .fr), "Annuler")
        XCTAssertEqual(L10n.t("common.cancel", language: .en), "Cancel")
        // Unknown key falls back to the key itself.
        XCTAssertEqual(L10n.t("zzz.nonexistent.key", language: .fr), "zzz.nonexistent.key")
    }

    // MARK: Helpers

    private static func sampleDocument() -> AdminDocument {
        AdminDocument(
            id: 1, type: "Facture", organisme: "EDF", titre: "Facture d'électricité",
            urgence: .orange, urgenceLabel: "Cette semaine", montant: "50 €",
            dateLimite: "2026-07-01", explication: "exp", action: "Payer",
            categorie: .energie, dateAjout: "2026-06-20", contenuBrut: nil
        )
    }
}

// MARK: - URLProtocol stub harness

/// Intercepts every request on its session and returns a canned response, so
/// network clients can be tested offline and deterministically.
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (HTTPURLResponse, Data))?

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        let (response, data) = handler(request)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

// MARK: - Network client tests (exercise the injectable network layer)

final class NetworkClientTests: XCTestCase {
    private struct Echo: Codable, Equatable { let ok: Bool; let value: Int }

    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    func testBackendPostJSONDecodesSuccessAndSendsHeaders() async throws {
        StubURLProtocol.handler = { req in
            XCTAssertEqual(req.httpMethod, "POST")
            XCTAssertEqual(req.value(forHTTPHeaderField: "X-App-Key"), "secret-key")
            XCTAssertEqual(req.value(forHTTPHeaderField: "Content-Type"), "application/json")
            XCTAssertTrue(req.url?.absoluteString.hasSuffix("/ai/analyze") ?? false)
            let body = #"{"ok":true,"value":7}"#.data(using: .utf8)!
            return (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, body)
        }
        let resp: Echo = try await BackendAPIClient.postJSON(
            path: "ai/analyze", body: ["x": 1],
            baseURL: URL(string: "https://example.test")!, appKey: "secret-key",
            session: StubURLProtocol.session())
        XCTAssertEqual(resp, Echo(ok: true, value: 7))
    }

    func testBackendPostJSONThrowsOnHTTPError() async {
        StubURLProtocol.handler = { req in
            (HTTPURLResponse(url: req.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!, Data())
        }
        do {
            let _: Echo = try await BackendAPIClient.postJSON(
                path: "ai/x", body: ["x": 1],
                baseURL: URL(string: "https://example.test")!, appKey: nil,
                session: StubURLProtocol.session())
            XCTFail("devait lever httpStatus")
        } catch BackendAPIClient.APIError.httpStatus(let code) {
            XCTAssertEqual(code, 500)
        } catch {
            XCTFail("erreur inattendue: \(error)")
        }
    }

    func testBackendPostJSONNotConfiguredWhenNoBaseURL() async {
        do {
            let _: Echo = try await BackendAPIClient.postJSON(
                path: "x", body: ["x": 1], baseURL: nil, session: StubURLProtocol.session())
            XCTFail("devait lever notConfigured")
        } catch BackendAPIClient.APIError.notConfigured {
            // expected
        } catch {
            XCTFail("erreur inattendue: \(error)")
        }
    }

    func testBackendPostJSONOmitsAppKeyHeaderWhenNil() async throws {
        StubURLProtocol.handler = { req in
            XCTAssertNil(req.value(forHTTPHeaderField: "X-App-Key"))
            let body = #"{"ok":false,"value":0}"#.data(using: .utf8)!
            return (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, body)
        }
        let _: Echo = try await BackendAPIClient.postJSON(
            path: "x", body: ["a": 1],
            baseURL: URL(string: "https://e.test")!, appKey: nil,
            session: StubURLProtocol.session())
    }
}

// MARK: - SupabaseAuth token lifecycle (injectable session + store)

final class SupabaseAuthTests: XCTestCase {
    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    private func freshStore(_ name: String) -> UserDefaults {
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testValidAccessTokenReturnsCachedWhenFresh() async throws {
        let base = URL(string: "https://supa.test")!
        let d = freshStore("test.supaauth.cached")
        d.set("CACHED", forKey: "l99.sb_access_token")
        d.set("R", forKey: "l99.sb_refresh_token")
        d.set(Date().timeIntervalSince1970 + 3600, forKey: "l99.sb_expires_at")
        StubURLProtocol.handler = { _ in
            XCTFail("un token frais ne doit pas déclencher de requête réseau")
            return (HTTPURLResponse(url: URL(string: "https://x")!, statusCode: 500, httpVersion: nil, headerFields: nil)!, Data())
        }
        let auth = SupabaseAuth(tokenStore: UserDefaultsTokenStorage(d), session: StubURLProtocol.session(),
                                baseURL: base, anonKey: "anon")
        let token = try await auth.validAccessToken()
        XCTAssertEqual(token, "CACHED")
    }

    func testSignsUpAnonymouslyAndPersistsTokens() async throws {
        let base = URL(string: "https://supa.test")!
        let d = freshStore("test.supaauth.signup")
        StubURLProtocol.handler = { req in
            XCTAssertEqual(req.value(forHTTPHeaderField: "apikey"), "anon-xyz")
            XCTAssertTrue(req.url?.absoluteString.contains("/auth/v1/signup") ?? false)
            let body = #"{"access_token":"AAA","refresh_token":"RRR","expires_in":3600}"#.data(using: .utf8)!
            return (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, body)
        }
        let auth = SupabaseAuth(tokenStore: UserDefaultsTokenStorage(d), session: StubURLProtocol.session(),
                                baseURL: base, anonKey: "anon-xyz")
        let token = try await auth.validAccessToken()  // no cache → anonymous signup
        XCTAssertEqual(token, "AAA")
        XCTAssertEqual(d.string(forKey: "l99.sb_access_token"), "AAA")
        XCTAssertEqual(d.string(forKey: "l99.sb_refresh_token"), "RRR")
    }

    func testForceRefreshUsesRefreshToken() async throws {
        let base = URL(string: "https://supa.test")!
        let d = freshStore("test.supaauth.refresh")
        d.set("OLD", forKey: "l99.sb_access_token")
        d.set("REFRESH", forKey: "l99.sb_refresh_token")
        d.set(Date().timeIntervalSince1970 + 3600, forKey: "l99.sb_expires_at")
        StubURLProtocol.handler = { req in
            XCTAssertTrue(req.url?.absoluteString.contains("grant_type=refresh_token") ?? false)
            let body = #"{"access_token":"NEW","refresh_token":"REFRESH2","expires_in":3600}"#.data(using: .utf8)!
            return (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, body)
        }
        let auth = SupabaseAuth(tokenStore: UserDefaultsTokenStorage(d), session: StubURLProtocol.session(),
                                baseURL: base, anonKey: "anon")
        let token = try await auth.forceRefresh()
        XCTAssertEqual(token, "NEW")
        XCTAssertEqual(d.string(forKey: "l99.sb_access_token"), "NEW")
    }

    func testNotConfiguredWhenNoBaseURL() async {
        let d = freshStore("test.supaauth.noconfig")
        let auth = SupabaseAuth(tokenStore: UserDefaultsTokenStorage(d), session: StubURLProtocol.session(),
                                baseURL: nil, anonKey: nil)
        do {
            _ = try await auth.validAccessToken()
            XCTFail("devait lever notConfigured")
        } catch SupabaseRESTClient.SupabaseError.notConfigured {
            // expected
        } catch {
            XCTFail("erreur inattendue: \(error)")
        }
    }
}

// MARK: - SupabaseRESTClient (injectable session + token, offline row decoding)

final class SupabaseRESTClientTests: XCTestCase {
    private final class Box: @unchecked Sendable { var n = 0 }

    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    private func client(token: @escaping @Sendable () async throws -> String = { "TOKEN" },
                        refresh: @escaping @Sendable () async throws -> String = { "TOKEN2" })
        -> SupabaseRESTClient {
        SupabaseRESTClient(
            session: StubURLProtocol.session(),
            baseURL: URL(string: "https://supa.test")!,
            anonKey: "anon",
            token: token,
            refresh: refresh)
    }

    private func ok(_ req: URLRequest, _ json: String) -> (HTTPURLResponse, Data) {
        (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
         json.data(using: .utf8)!)
    }

    func testFetchDocumentsDecodesRows() async throws {
        StubURLProtocol.handler = { req in
            XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer TOKEN")
            XCTAssertEqual(req.value(forHTTPHeaderField: "apikey"), "anon")
            return self.ok(req, """
            [{"id":42,"device_id":"dev","type":"Facture","organisme":"EDF","titre":"F",
              "urgence":"orange","urgence_label":"Cette semaine","urgence_icon":"x",
              "montant":"50 €","date_limite":null,"explication":"e","action":"a",
              "categorie":"energie","image_uri":null,"date_ajout":"2026-06-20","contenu_brut":null}]
            """)
        }
        let docs = try await client().fetchDocuments()
        XCTAssertEqual(docs?.count, 1)
        XCTAssertEqual(docs?.first?.id, 42)
        XCTAssertEqual(docs?.first?.urgence, .orange)
        XCTAssertEqual(docs?.first?.categorie, .energie)
        XCTAssertEqual(docs?.first?.montant, "50 €")
    }

    func testFetchHistoryDecodesRows() async throws {
        StubURLProtocol.handler = { req in
            self.ok(req, """
            [{"id":"h1","device_id":"dev","type":"view","timestamp":1700000000000,
              "title":"T","description":"d","document_id":null,"document_title":null}]
            """)
        }
        let history = try await client().fetchHistory()
        XCTAssertEqual(history?.count, 1)
        XCTAssertEqual(history?.first?.id, "h1")
        XCTAssertEqual(history?.first?.title, "T")
    }

    func testFetchFamilyDecodesRows() async throws {
        StubURLProtocol.handler = { req in
            self.ok(req, """
            [{"id":"f1","device_id":"dev","prenom":"Paul","nom":null,"telephone":null,
              "email":null,"avatar":"person.fill","role":"viewer","date_ajout":"2026-06-20",
              "dernier_acces":null,"notifications_actives":true}]
            """)
        }
        let members = try await client().fetchFamilyMembers()
        XCTAssertEqual(members?.count, 1)
        XCTAssertEqual(members?.first?.prenom, "Paul")
        XCTAssertEqual(members?.first?.role, .viewer)
    }

    func test401TriggersRefreshThenSucceeds() async throws {
        let box = Box()
        StubURLProtocol.handler = { req in
            box.n += 1
            if box.n == 1 {
                return (HTTPURLResponse(url: req.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!, Data())
            }
            // Second attempt must carry the refreshed token.
            XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer TOKEN2")
            return self.ok(req, "[]")
        }
        let docs = try await client().fetchDocuments()
        XCTAssertEqual(docs?.count, 0)
        XCTAssertEqual(box.n, 2, "le 401 doit déclencher exactement un retry")
    }

    func testFetchReturnsNilWhenNotConfigured() async throws {
        let c = SupabaseRESTClient(
            session: StubURLProtocol.session(),
            baseURL: nil, anonKey: nil,
            token: { "T" }, refresh: { "T" })
        let docs = try await c.fetchDocuments()
        XCTAssertNil(docs, "Supabase non configuré → nil (fallback local)")
    }

    // MARK: - Documents « 6 questions » (colonnes de
    // supabase/migrations/20261119_documents_insights.sql)

    /// URLProtocol transmet le corps en stream, pas en `httpBody`.
    private func requestBody(_ req: URLRequest) -> Data? {
        if let data = req.httpBody { return data }
        guard let stream = req.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let capacity = 4096
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: capacity)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: capacity)
            guard read > 0 else { break }
            data.append(buffer, count: read)
        }
        return data
    }

    private func document(withInsights: Bool) -> AdminDocument {
        AdminDocument(
            type: "Courrier", organisme: "CPAM", titre: "Remboursement",
            urgence: .rouge, explication: "e", action: "a", categorie: .sante,
            actions: withInsights ? [.verifierArnaque, .ignorer] : nil,
            riskSignals: withInsights ? ["Paiement demandé par carte cadeau"] : nil,
            scamRisk: withInsights ? .eleve : nil,
            familySummary: withInsights ? "Courrier suspect, je ne paie pas." : nil
        )
    }

    func testFetchDocumentsDecodesInsightColumns() async throws {
        StubURLProtocol.handler = { req in
            self.ok(req, """
            [{"id":42,"device_id":"dev","type":"Facture","organisme":"EDF","titre":"F",
              "urgence":"rouge","urgence_label":"Urgent","urgence_icon":"x",
              "montant":null,"date_limite":null,"explication":"e","action":"a",
              "categorie":"energie","image_uri":null,"date_ajout":"2026-06-20","contenu_brut":null,
              "actions":["payer","contester"],"risk_signals":["Menace sous 24 h"],
              "scam_risk":"eleve","family_summary":"À surveiller."}]
            """)
        }
        let doc = try await client().fetchDocuments()?.first
        XCTAssertEqual(doc?.actions, [.payer, .contester])
        XCTAssertEqual(doc?.riskSignals, ["Menace sous 24 h"])
        XCTAssertEqual(doc?.scamRisk, .eleve)
        XCTAssertEqual(doc?.familySummary, "À surveiller.")
        XCTAssertTrue(doc?.hasInsights == true)
    }

    /// An unknown level must decode to nil — "not evaluated" — and never to
    /// `.aucun`: silence must not read as "no risk".
    func testUnknownScamRiskDecodesToNilNotAucun() async throws {
        StubURLProtocol.handler = { req in
            self.ok(req, """
            [{"id":43,"device_id":"dev","type":"F","organisme":"O","titre":"T",
              "urgence":"vert","urgence_label":"","urgence_icon":"","montant":null,
              "date_limite":null,"explication":"e","action":"a","categorie":"tous",
              "image_uri":null,"date_ajout":"2026-06-20","contenu_brut":null,
              "scam_risk":"niveau_inconnu"}]
            """)
        }
        let doc = try await client().fetchDocuments()?.first
        XCTAssertNil(doc?.scamRisk, "un niveau inconnu doit rester « non évalué »")
        XCTAssertNotEqual(doc?.scamRisk, .aucun)
    }

    func testUpsertDocumentSendsInsightColumns() async throws {
        let box = Box()
        StubURLProtocol.handler = { req in
            box.n += 1
            // The client posts an array of rows: `body: [row]`.
            guard let data = self.requestBody(req),
                  let rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]],
                  let row = rows.first else {
                return self.ok(req, "[]")
            }
            XCTAssertEqual(rows.count, 1)
            XCTAssertEqual(row["actions"] as? [String], ["verifier_arnaque", "ignorer"])
            XCTAssertEqual(row["risk_signals"] as? [String], ["Paiement demandé par carte cadeau"])
            XCTAssertEqual(row["scam_risk"] as? String, "eleve")
            XCTAssertEqual(row["family_summary"] as? String, "Courrier suspect, je ne paie pas.")
            return self.ok(req, "[]")
        }
        try await client().upsertDocument(document(withInsights: true))
        XCTAssertEqual(box.n, 1, "l'upsert doit avoir été émis")
    }

    /// A document without insights must omit the keys entirely: that is what
    /// keeps it writable against a schema that predates the migration.
    func testUpsertDocumentOmitsInsightColumnsWhenAbsent() async throws {
        let box = Box()
        StubURLProtocol.handler = { req in
            box.n += 1
            guard let data = self.requestBody(req),
                  let rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]],
                  let row = rows.first else {
                return self.ok(req, "[]")
            }
            for key in ["actions", "risk_signals", "scam_risk", "family_summary"] {
                XCTAssertNil(row[key], "\(key) doit être absent quand la valeur est nulle")
            }
            return self.ok(req, "[]")
        }
        try await client().upsertDocument(document(withInsights: false))
        XCTAssertEqual(box.n, 1, "l'upsert doit avoir été émis")
    }

    // MARK: EditorialContent

    func testEditorialArticlesParityAcrossLanguages() {
        let reference = EditorialContent.articles(.fr)
        XCTAssertFalse(reference.isEmpty, "le catalogue FR ne doit pas être vide")
        for language in AppLanguage.allCases {
            let articles = EditorialContent.articles(language)
            XCTAssertEqual(articles.map(\.id), reference.map(\.id),
                           "\(language) doit proposer les mêmes articles, dans le même ordre")
            for (article, ref) in zip(articles, reference) {
                XCTAssertEqual(article.blocks.count, ref.blocks.count,
                               "\(language)/\(article.id) doit avoir le même nombre de sections que le FR")
                XCTAssertFalse(article.title.isEmpty)
                XCTAssertFalse(article.summary.isEmpty)
                for block in article.blocks {
                    XCTAssertFalse(block.heading.isEmpty)
                    XCTAssertFalse(block.body.isEmpty)
                }
            }
        }
    }

    func testEditorialArticleLookup() {
        XCTAssertNotNil(EditorialContent.article(id: "arnaques", language: .en))
        XCTAssertNil(EditorialContent.article(id: "inexistant", language: .fr))
    }
}


// MARK: - Token storage (audit 27/11/2026, finding M1)

/// Vérifie que la session passe bien par `TokenStorage` (Keychain en prod) et
/// que les installations existantes migrent hors de UserDefaults.
final class TokenStorageTests: XCTestCase {
    /// Stockage mémoire : même contrat que le Keychain, sans trousseau.
    private final class InMemoryTokenStorage: TokenStorage, @unchecked Sendable {
        private var values: [String: String] = [:]
        func string(forKey key: String) -> String? { values[key] }
        func double(forKey key: String) -> Double { Double(values[key] ?? "") ?? 0 }
        func setString(_ value: String?, forKey key: String) { values[key] = value }
        func setDouble(_ value: Double, forKey key: String) { values[key] = String(value) }
    }

    func testSignedUpSessionIsWrittenToInjectedStorage() async throws {
        let base = URL(string: "https://supa.test")!
        let storage = InMemoryTokenStorage()
        StubURLProtocol.handler = { req in
            let body = #"{"access_token":"KEYCHAIN_A","refresh_token":"R1","expires_in":3600}"#
                .data(using: .utf8)!
            return (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, body)
        }
        let auth = SupabaseAuth(tokenStore: storage, session: StubURLProtocol.session(),
                                baseURL: base, anonKey: "anon")
        let token = try await auth.validAccessToken()
        XCTAssertEqual(token, "KEYCHAIN_A")
        XCTAssertEqual(storage.string(forKey: "l99.sb_access_token"), "KEYCHAIN_A")
        XCTAssertEqual(storage.string(forKey: "l99.sb_refresh_token"), "R1")
        XCTAssertGreaterThan(storage.double(forKey: "l99.sb_expires_at"), 0)
    }

    func testMigrationMovesLegacyUserDefaultsIntoTargetStorage() {
        let name = "test.tokenmigration.legacy"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }

        let expiry = Date().timeIntervalSince1970 + 3600
        defaults.set("LEGACY_A", forKey: TokenMigration.accessKey)
        defaults.set("LEGACY_R", forKey: TokenMigration.refreshKey)
        defaults.set(expiry, forKey: TokenMigration.expiryKey)

        let storage = InMemoryTokenStorage()
        TokenMigration.migrateIfNeeded(from: defaults, into: storage)

        XCTAssertEqual(storage.string(forKey: TokenMigration.accessKey), "LEGACY_A")
        XCTAssertEqual(storage.string(forKey: TokenMigration.refreshKey), "LEGACY_R")
        XCTAssertEqual(storage.double(forKey: TokenMigration.expiryKey), expiry, accuracy: 0.001)
        // Les copies en clair sont effacées.
        XCTAssertNil(defaults.string(forKey: TokenMigration.accessKey))
        XCTAssertNil(defaults.string(forKey: TokenMigration.refreshKey))
    }

    func testMigrationKeepsExistingSessionAndDoesNotOverwrite() {
        let name = "test.tokenmigration.existing"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("OLD_ACCESS", forKey: TokenMigration.accessKey)
        let storage = InMemoryTokenStorage()
        storage.setString("NEW_ACCESS", forKey: TokenMigration.accessKey)

        TokenMigration.migrateIfNeeded(from: defaults, into: storage)

        XCTAssertEqual(storage.string(forKey: TokenMigration.accessKey), "NEW_ACCESS")
        // Pas de migration : la copie historique reste en place, on n'efface pas
        // une source qu'on n'a pas consommée.
        XCTAssertEqual(defaults.string(forKey: TokenMigration.accessKey), "OLD_ACCESS")
    }
}

/// Identité Supabase partagée avec RevenueCat (audit 03/12/2026, finding F9).
///
/// `premium_entitlements.user_id` est indexée sur `auth.uid()` ; le webhook
/// RevenueCat ne peut écrire sur la bonne ligne que si l'appUserID RevenueCat
/// vaut ce même `sub`. On vérifie ici le décodage local du JWT (sans réseau, sans
/// vérification de signature) qui alimente `Purchases.configure(appUserID:)`.
final class SupabaseIdentityTests: XCTestCase {
    private final class MemoryStorage: TokenStorage, @unchecked Sendable {
        private var values: [String: String] = [:]
        func string(forKey key: String) -> String? { values[key] }
        func double(forKey key: String) -> Double { Double(values[key] ?? "") ?? 0 }
        func setString(_ value: String?, forKey key: String) { values[key] = value }
        func setDouble(_ value: Double, forKey key: String) { values[key] = String(value) }
    }

    /// Construit un JWT synthétique (base64url, sans padding) avec le payload donné.
    private func jwt(_ payload: [String: Any]) -> String {
        func segment(_ object: [String: Any]) -> String {
            let data = try! JSONSerialization.data(withJSONObject: object)
            return data.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
        return "\(segment(["alg": "HS256", "typ": "JWT"])).\(segment(payload)).signature"
    }

    func testUserIDIsReadFromJWTSubject() {
        let token = jwt(["sub": "8f14e45f-ceea-467a-9d1a-0d6c1f3a2b77", "role": "anon"])
        XCTAssertEqual(SupabaseAuth.userID(fromJWT: token), "8f14e45f-ceea-467a-9d1a-0d6c1f3a2b77")
    }

    func testUserIDRejectsMalformedTokens() {
        XCTAssertNil(SupabaseAuth.userID(fromJWT: "not-a-jwt"))
        XCTAssertNil(SupabaseAuth.userID(fromJWT: "a.b"))
        XCTAssertNil(SupabaseAuth.userID(fromJWT: "a.!!!.c"))
        XCTAssertNil(SupabaseAuth.userID(fromJWT: jwt(["role": "anon"])), "pas de sub")
        XCTAssertNil(SupabaseAuth.userID(fromJWT: jwt(["sub": ""])), "sub vide")
    }

    func testPersistedUserIDReadsStorageWithoutNetwork() {
        let storage = MemoryStorage()
        XCTAssertNil(SupabaseAuth.persistedUserID(from: storage))
        storage.setString(jwt(["sub": "abc-123"]), forKey: SupabaseAuth.accessTokenKey)
        XCTAssertEqual(SupabaseAuth.persistedUserID(from: storage), "abc-123")
    }
}
