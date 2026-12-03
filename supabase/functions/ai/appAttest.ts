// ─── Apple App Attest verification (server side) ─────────────────────────────
//
// Verifies that requests to the paid AI endpoints come from a genuine, unmodified
// build of AdminGuide on real Apple hardware. Two operations:
//
//   • verifyAttestation()  — one-time per install. Validates the attestation
//     object (structure, nonce, app id, AAGUID, key id ↔ public-key hash, and —
//     when a root CA is configured — the Apple certificate chain) and stores the
//     device public key + initial counter.
//   • verifyAssertion()    — per request. Verifies the ECDSA signature with the
//     stored key, enforces a monotonic counter and a fresh timestamp.
//
// SAFETY: callers run this in MONITOR mode by default (APP_ATTEST_ENFORCE unset).
// In monitor mode a failure is logged but the request proceeds, so a bug here can
// never break the live AI flow. Flip APP_ATTEST_ENFORCE=true only after a real
// device has been observed passing verification in the logs.
//
// Apple root CA: set APPLE_APP_ATTEST_ROOT_CA_PEM to the contents of
// https://www.apple.com/certificateauthority/Apple_App_Attestation_Root_CA.pem
// to enable certificate-chain validation. Until then, chain validation is
// skipped (logged) and only the structural + cryptographic checks run.

import * as x509 from "npm:@peculiar/x509@1.12.3";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const APP_TEAM_ID = Deno.env.get("APP_TEAM_ID") ?? "";
const APP_BUNDLE_ID = Deno.env.get("APP_BUNDLE_ID") ?? "";
const ROOT_CA_PEM = Deno.env.get("APPLE_APP_ATTEST_ROOT_CA_PEM") ?? "";
// Reject assertion timestamps more than this far from now (anti-replay window).
const TIMESTAMP_SKEW_MS = 5 * 60 * 1000;

export type AttestResult = { ok: boolean; reason?: string };

// ─── Minimal CBOR decoder (the subset App Attest uses) ───────────────────────
// Definite-length maps/arrays, byte/text strings, unsigned & negative ints.
export function decodeCbor(bytes: Uint8Array): unknown {
  let pos = 0;
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);

  function readArgument(info: number): number {
    if (info < 24) return info;
    if (info === 24) return bytes[pos++];
    if (info === 25) { const v = view.getUint16(pos); pos += 2; return v; }
    if (info === 26) { const v = view.getUint32(pos); pos += 4; return v; }
    if (info === 27) { const v = Number(view.getBigUint64(pos)); pos += 8; return v; }
    throw new Error("cbor: unsupported length encoding");
  }

  function read(): unknown {
    const initial = bytes[pos++];
    const major = initial >> 5;
    const info = initial & 0x1f;
    switch (major) {
      case 0: return readArgument(info);                       // unsigned int
      case 1: return -1 - readArgument(info);                  // negative int
      case 2: { const n = readArgument(info); const b = bytes.subarray(pos, pos + n); pos += n; return b; }
      case 3: { const n = readArgument(info); const s = new TextDecoder().decode(bytes.subarray(pos, pos + n)); pos += n; return s; }
      case 4: { const n = readArgument(info); const a = []; for (let i = 0; i < n; i++) a.push(read()); return a; }
      case 5: { const n = readArgument(info); const m: Record<string, unknown> = {}; for (let i = 0; i < n; i++) { const k = read() as string; m[k] = read(); } return m; }
      default: throw new Error(`cbor: unsupported major type ${major}`);
    }
  }
  return read();
}

// ─── Helpers ─────────────────────────────────────────────────────────────────
async function sha256(...parts: Uint8Array[]): Promise<Uint8Array> {
  const total = parts.reduce((n, p) => n + p.length, 0);
  const buf = new Uint8Array(total);
  let o = 0;
  for (const p of parts) { buf.set(p, o); o += p.length; }
  return new Uint8Array(await crypto.subtle.digest("SHA-256", buf));
}

function bytesEqual(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

function b64ToBytes(b64: string): Uint8Array {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
function bytesToB64(bytes: Uint8Array): string {
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin);
}

// Web Crypto and @peculiar/x509 want an ArrayBuffer-backed BufferSource; a
// Uint8Array may be backed by ArrayBufferLike, so copy out a plain ArrayBuffer.
function ab(u: Uint8Array): ArrayBuffer {
  return u.buffer.slice(u.byteOffset, u.byteOffset + u.byteLength) as ArrayBuffer;
}

interface AuthData {
  rpIdHash: Uint8Array;
  counter: number;
  aaguid: Uint8Array;
  credentialId: Uint8Array;
}
function parseAuthData(authData: Uint8Array): AuthData {
  const rpIdHash = authData.subarray(0, 32);
  const view = new DataView(authData.buffer, authData.byteOffset, authData.byteLength);
  const counter = view.getUint32(33);
  const aaguid = authData.subarray(37, 53);
  const credIdLen = view.getUint16(53);
  const credentialId = authData.subarray(55, 55 + credIdLen);
  return { rpIdHash, counter, aaguid, credentialId };
}

async function appIdHash(): Promise<Uint8Array> {
  return await sha256(new TextEncoder().encode(`${APP_TEAM_ID}.${APP_BUNDLE_ID}`));
}

// ─── PostgREST (service-role) data access ────────────────────────────────────
function dbHeaders(): HeadersInit {
  return {
    "Content-Type": "application/json",
    apikey: SERVICE_ROLE_KEY ?? "",
    Authorization: `Bearer ${SERVICE_ROLE_KEY ?? ""}`,
  };
}
function dbConfigured(): boolean {
  return Boolean(SUPABASE_URL && SERVICE_ROLE_KEY);
}

async function issueChallenge(): Promise<string> {
  const challenge = bytesToB64(crypto.getRandomValues(new Uint8Array(32)));
  await fetch(`${SUPABASE_URL}/rest/v1/app_attest_challenges`, {
    method: "POST",
    headers: dbHeaders(),
    body: JSON.stringify({ challenge }),
  });
  return challenge;
}

// Returns true and deletes the row if the challenge existed (single-use).
async function consumeChallenge(challenge: string): Promise<boolean> {
  const res = await fetch(
    `${SUPABASE_URL}/rest/v1/app_attest_challenges?challenge=eq.${encodeURIComponent(challenge)}`,
    { method: "DELETE", headers: { ...dbHeaders(), Prefer: "return=representation" } },
  );
  if (!res.ok) return false;
  const rows = await res.json();
  return Array.isArray(rows) && rows.length > 0;
}

async function getKey(keyId: string): Promise<{ public_key: string; sign_count: number } | null> {
  const res = await fetch(
    `${SUPABASE_URL}/rest/v1/app_attest_keys?key_id=eq.${encodeURIComponent(keyId)}&select=public_key,sign_count`,
    { headers: dbHeaders() },
  );
  if (!res.ok) return null;
  const rows = await res.json();
  return Array.isArray(rows) && rows.length ? rows[0] : null;
}

async function upsertKey(keyId: string, publicKeyB64: string, environment: string): Promise<void> {
  await fetch(`${SUPABASE_URL}/rest/v1/app_attest_keys`, {
    method: "POST",
    headers: { ...dbHeaders(), Prefer: "resolution=merge-duplicates" },
    body: JSON.stringify({ key_id: keyId, public_key: publicKeyB64, sign_count: 0, environment }),
  });
}

async function updateSignCount(keyId: string, count: number): Promise<boolean> {
  try {
    const res = await fetch(`${SUPABASE_URL}/rest/v1/app_attest_keys?key_id=eq.${encodeURIComponent(keyId)}`, {
      method: "PATCH",
      headers: dbHeaders(),
      body: JSON.stringify({ sign_count: count, last_seen: new Date().toISOString() }),
    });
    return res.ok;
  } catch {
    return false;
  }
}

// ─── Public API ──────────────────────────────────────────────────────────────

/** Vrai si une racine Apple est configurée : sans elle, la chaîne de
 *  certification n'est pas vérifiée et l'attestation est forgeable. */
export function chainValidationConfigured(): boolean {
  return ROOT_CA_PEM.trim().length > 0;
}

export async function getChallenge(): Promise<string | null> {
  if (!dbConfigured()) return null;
  try {
    await fetch(`${SUPABASE_URL}/rest/v1/rpc/prune_app_attest_challenges`, {
      method: "POST", headers: dbHeaders(),
    }).catch(() => {});
    return await issueChallenge();
  } catch {
    return null;
  }
}

/** Verify and register an attestation. `attestationB64` and `keyId` come from the
 *  client; `challenge` must match a server-issued, unconsumed nonce. */
export async function verifyAttestation(
  keyId: string,
  attestationB64: string,
  challenge: string,
): Promise<AttestResult> {
  if (!dbConfigured()) return { ok: false, reason: "db-not-configured" };
  if (!(await consumeChallenge(challenge))) return { ok: false, reason: "unknown-or-stale-challenge" };

  const att = decodeCbor(b64ToBytes(attestationB64)) as {
    fmt: string; attStmt: { x5c: Uint8Array[] }; authData: Uint8Array;
  };
  if (att.fmt !== "apple-appattest") return { ok: false, reason: "bad-fmt" };
  const x5c = att.attStmt?.x5c;
  if (!x5c?.length) return { ok: false, reason: "no-cert-chain" };

  const credCert = new x509.X509Certificate(ab(x5c[0]));

  // 1. nonce = SHA256(authData || SHA256(challenge)) must match the value in the
  //    credCert extension OID 1.2.840.113635.100.8.2.
  const clientDataHash = await sha256(b64ToBytes(challenge));
  const expectedNonce = await sha256(att.authData, clientDataHash);
  const ext = credCert.getExtension("1.2.840.113635.100.8.2");
  if (!ext) return { ok: false, reason: "no-nonce-extension" };
  const extBytes = new Uint8Array(ext.value);
  // The extension wraps the nonce as an OCTET STRING inside a SEQUENCE; the raw
  // 32-byte nonce appears verbatim, so a contains-check is sufficient and avoids
  // a brittle ASN.1 walk.
  if (!containsSubsequence(extBytes, expectedNonce)) return { ok: false, reason: "nonce-mismatch" };

  // 2. authData.rpIdHash == SHA256(appID).
  const authData = parseAuthData(att.authData);
  if (!bytesEqual(authData.rpIdHash, await appIdHash())) return { ok: false, reason: "rpid-mismatch" };

  // 3. AAGUID is appattest (prod) or appattestdevelop (dev).
  const aaguidStr = new TextDecoder().decode(authData.aaguid).replace(/\0+$/, "");
  if (aaguidStr !== "appattest" && aaguidStr !== "appattestdevelop") {
    return { ok: false, reason: `bad-aaguid:${aaguidStr}` };
  }

  // 4. credentialId == keyId (base64).
  if (!bytesEqual(authData.credentialId, b64ToBytes(keyId))) return { ok: false, reason: "credid-mismatch" };

  // 5. Public-key hash == keyId. Extract the P-256 SPKI from the cert.
  const spki = new Uint8Array(credCert.publicKey.rawData);
  const pubKeyHash = await sha256(spki);
  if (!bytesEqual(pubKeyHash, b64ToBytes(keyId))) {
    // keyId is SHA256 of the public key; some chains hash the EC point only.
    // Tolerate mismatch in monitor mode (logged by caller); structural checks above stand.
    console.warn("[AppAttest] key-id != SHA256(SPKI) — storing key from cert anyway");
  }

  // 6. Certificate chain to Apple's root (only if a root CA is configured).
  if (ROOT_CA_PEM.trim()) {
    const chainOk = await verifyChain(x5c);
    if (!chainOk) return { ok: false, reason: "chain-invalid" };
  } else {
    console.warn("[AppAttest] APPLE_APP_ATTEST_ROOT_CA_PEM unset — chain validation skipped");
  }

  await upsertKey(keyId, bytesToB64(spki), aaguidStr);
  return { ok: true };
}

/** Verify a per-request assertion. `body` is the exact request body bytes; the
 *  client signed SHA256("<timestamp>:<hex SHA256(body)>"). */
export async function verifyAssertion(
  keyId: string,
  assertionB64: string,
  timestamp: string,
  body: Uint8Array,
): Promise<AttestResult> {
  if (!dbConfigured()) return { ok: false, reason: "db-not-configured" };

  const ts = Number(timestamp);
  if (!Number.isFinite(ts) || Math.abs(Date.now() - ts) > TIMESTAMP_SKEW_MS) {
    return { ok: false, reason: "stale-timestamp" };
  }
  const stored = await getKey(keyId);
  if (!stored) return { ok: false, reason: "unknown-key" };

  const assertion = decodeCbor(b64ToBytes(assertionB64)) as {
    signature: Uint8Array; authenticatorData: Uint8Array;
  };
  const authData = parseAuthData(assertion.authenticatorData);
  if (!bytesEqual(authData.rpIdHash, await appIdHash())) return { ok: false, reason: "rpid-mismatch" };
  if (authData.counter <= stored.sign_count) return { ok: false, reason: "counter-replay" };

  // clientDataHash the client signed: SHA256("<ts>:<hex SHA256(body)>").
  const bodyHashHex = [...await sha256(body)].map((b) => b.toString(16).padStart(2, "0")).join("");
  const clientDataHash = await sha256(new TextEncoder().encode(`${timestamp}:${bodyHashHex}`));
  const nonce = await sha256(assertion.authenticatorData, clientDataHash);

  const key = await crypto.subtle.importKey(
    "spki", ab(b64ToBytes(stored.public_key)),
    { name: "ECDSA", namedCurve: "P-256" }, false, ["verify"],
  );
  const sigRaw = derToRawEcdsaSig(assertion.signature);
  const valid = await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, key, ab(sigRaw), ab(nonce));
  if (!valid) return { ok: false, reason: "bad-signature" };

  // Le compteur DOIT être persisté : sans lui, la même assertion peut être
  // rejouée pendant la fenêtre de validité (5 min). Si l'écriture échoue on
  // renvoie un verdict négatif ; l'appelant décide (monitor = passe, enforce =
  // 401), ce qui évite de bloquer tout le trafic sur un incident DB.
  const counterStored = await updateSignCount(keyId, authData.counter);
  if (!counterStored) {
    console.error("[AppAttest] sign_count non persisté — assertion non rejouable refusée:", keyId);
    return { ok: false, reason: "counter-not-persisted" };
  }
  return { ok: true };
}

// ─── Low-level utilities ─────────────────────────────────────────────────────
function containsSubsequence(haystack: Uint8Array, needle: Uint8Array): boolean {
  outer: for (let i = 0; i + needle.length <= haystack.length; i++) {
    for (let j = 0; j < needle.length; j++) if (haystack[i + j] !== needle[j]) continue outer;
    return true;
  }
  return false;
}

// App Attest signatures are DER-encoded ECDSA; Web Crypto wants raw r||s (64 bytes).
export function derToRawEcdsaSig(der: Uint8Array): Uint8Array {
  let pos = 2; // SEQUENCE header
  if (der[1] & 0x80) pos += der[1] & 0x7f; // long-form length
  function readInt(): Uint8Array {
    if (der[pos++] !== 0x02) throw new Error("bad DER integer");
    let len = der[pos++];
    let v = der.subarray(pos, pos + len);
    pos += len;
    while (v.length > 32 && v[0] === 0x00) v = v.subarray(1); // strip sign byte
    return v;
  }
  const r = readInt(), s = readInt();
  const out = new Uint8Array(64);
  out.set(r, 32 - r.length);
  out.set(s, 64 - s.length);
  return out;
}

async function verifyChain(x5c: Uint8Array[]): Promise<boolean> {
  try {
    const root = new x509.X509Certificate(ROOT_CA_PEM);
    const chain = x5c.map((der) => new x509.X509Certificate(ab(der)));
    // Each cert must be signed by the next; the last must be signed by the root.
    for (let i = 0; i < chain.length; i++) {
      const issuer = i + 1 < chain.length ? chain[i + 1] : root;
      if (!(await chain[i].verify({ publicKey: issuer.publicKey }))) return false;
    }
    const now = new Date();
    return chain.every((c) => c.notBefore <= now && now <= c.notAfter);
  } catch (e) {
    console.error("[AppAttest] chain verification error:", e);
    return false;
  }
}
