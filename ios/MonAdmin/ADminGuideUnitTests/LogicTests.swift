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
        let auth = SupabaseAuth(store: d, session: StubURLProtocol.session(),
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
        let auth = SupabaseAuth(store: d, session: StubURLProtocol.session(),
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
        let auth = SupabaseAuth(store: d, session: StubURLProtocol.session(),
                                baseURL: base, anonKey: "anon")
        let token = try await auth.forceRefresh()
        XCTAssertEqual(token, "NEW")
        XCTAssertEqual(d.string(forKey: "l99.sb_access_token"), "NEW")
    }

    func testNotConfiguredWhenNoBaseURL() async {
        let d = freshStore("test.supaauth.noconfig")
        let auth = SupabaseAuth(store: d, session: StubURLProtocol.session(),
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
