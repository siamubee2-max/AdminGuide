import Foundation
#if canImport(DeviceCheck)
import DeviceCheck
import CryptoKit
#endif

/// Client side of Apple **App Attest**. Proves to the backend that requests come
/// from a genuine, unmodified build of this app running on real Apple hardware —
/// closing the gap that the bundled `X-App-Key` (extractable from the IPA) leaves
/// open (wallet-DoS on the paid AI endpoints, free-tier reinstall bypass).
///
/// Protocol:
///   1. One-time **registration** per install: generate a hardware key, attest it
///      against a server-issued challenge, and POST the attestation so the server
///      can verify the Apple certificate chain and store the public key.
///   2. Per request: generate an **assertion** over `SHA256(timestamp : SHA256(body))`
///      and send it alongside the request. The server verifies the signature with
///      the stored key and rejects stale timestamps / non-increasing counters.
///
/// Graceful by design: on the Simulator, on devices without App Attest, or on any
/// failure, every method is a no-op and the caller falls back to the existing
/// `X-App-Key`-only contract. The **server** decides whether attestation is
/// mandatory (`APP_ATTEST_ENFORCE`), so the client always fails open.
actor AppAttestService {
    static let shared = AppAttestService()

    private let keyIdDefaultsKey = "l99.appattest.keyId"
    private let registeredDefaultsKey = "l99.appattest.registered"

    private var inFlightRegistration: Task<String?, Never>?

    #if canImport(DeviceCheck)
    private let service = DCAppAttestService.shared
    #endif

    nonisolated var isSupported: Bool {
        #if canImport(DeviceCheck)
        return DCAppAttestService.shared.isSupported
        #else
        return false
        #endif
    }

    /// Best-effort attestation headers for a request whose JSON body is `body`.
    /// Returns an empty dictionary when unsupported or on any error — callers
    /// merge it into their request unconditionally.
    func headers(
        for body: Data,
        baseURL: URL,
        appKey: String?,
        session: URLSession
    ) async -> [String: String] {
        #if canImport(DeviceCheck)
        guard service.isSupported else { return [:] }
        guard let keyId = await registeredKeyId(baseURL: baseURL, appKey: appKey, session: session)
        else { return [:] }
        do {
            let ts = String(Int(Date().timeIntervalSince1970 * 1000))
            let bodyHash = SHA256.hash(data: body).hexString
            let clientData = Data("\(ts):\(bodyHash)".utf8)
            let clientDataHash = Data(SHA256.hash(data: clientData))
            let assertion = try await service.generateAssertion(keyId, clientDataHash: clientDataHash)
            return [
                "X-Attest-Key-Id": keyId,
                "X-Attest-Assertion": assertion.base64EncodedString(),
                "X-Attest-Timestamp": ts,
            ]
        } catch {
            return [:]
        }
        #else
        return [:]
        #endif
    }

    // MARK: - Registration (one-time per install)

    #if canImport(DeviceCheck)
    /// The attested key id, performing registration once if needed. Coalesces
    /// concurrent callers onto a single registration task. Returns nil on failure.
    private func registeredKeyId(baseURL: URL, appKey: String?, session: URLSession) async -> String? {
        let defaults = UserDefaults.standard
        if let keyId = defaults.string(forKey: keyIdDefaultsKey),
           defaults.bool(forKey: registeredDefaultsKey) {
            return keyId
        }
        if let inFlight = inFlightRegistration { return await inFlight.value }
        let task = Task<String?, Never> { [self] in
            await register(baseURL: baseURL, appKey: appKey, session: session)
        }
        inFlightRegistration = task
        let result = await task.value
        inFlightRegistration = nil
        return result
    }

    private func register(baseURL: URL, appKey: String?, session: URLSession) async -> String? {
        let defaults = UserDefaults.standard
        do {
            // Reuse an existing (un-registered) key id if we already minted one.
            let keyId: String
            if let existing = defaults.string(forKey: keyIdDefaultsKey) {
                keyId = existing
            } else {
                keyId = try await service.generateKey()
                defaults.set(keyId, forKey: keyIdDefaultsKey)
            }

            let challenge = try await fetchChallenge(baseURL: baseURL, appKey: appKey, session: session)
            let clientDataHash = Data(SHA256.hash(data: Data(challenge.utf8)))
            let attestation = try await service.attestKey(keyId, clientDataHash: clientDataHash)

            try await postAttestation(
                keyId: keyId,
                attestation: attestation,
                challenge: challenge,
                baseURL: baseURL,
                appKey: appKey,
                session: session
            )
            defaults.set(true, forKey: registeredDefaultsKey)
            return keyId
        } catch {
            return nil
        }
    }

    private func fetchChallenge(baseURL: URL, appKey: String?, session: URLSession) async throws -> String {
        var request = URLRequest(url: baseURL.appending(path: "ai/attest-challenge"))
        request.httpMethod = "POST"
        if let appKey { request.setValue(appKey, forHTTPHeaderField: "X-App-Key") }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw AttestError.challengeFailed
        }
        let decoded = try JSONDecoder().decode(ChallengeResponse.self, from: data)
        return decoded.challenge
    }

    private func postAttestation(
        keyId: String,
        attestation: Data,
        challenge: String,
        baseURL: URL,
        appKey: String?,
        session: URLSession
    ) async throws {
        var request = URLRequest(url: baseURL.appending(path: "ai/attest"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let appKey { request.setValue(appKey, forHTTPHeaderField: "X-App-Key") }
        let payload = AttestPayload(
            keyId: keyId,
            attestation: attestation.base64EncodedString(),
            challenge: challenge
        )
        request.httpBody = try JSONEncoder().encode(payload)
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw AttestError.registrationFailed
        }
    }

    private enum AttestError: Error { case challengeFailed, registrationFailed }
    private struct ChallengeResponse: Decodable { let challenge: String }
    private struct AttestPayload: Encodable {
        let keyId: String
        let attestation: String
        let challenge: String
    }
    #endif
}

#if canImport(DeviceCheck)
private extension SHA256.Digest {
    var hexString: String { map { String(format: "%02x", $0) }.joined() }
}
#endif
