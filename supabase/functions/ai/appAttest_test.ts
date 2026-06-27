// Unit tests for the pure parsers in appAttest.ts. Run: deno test
import { assert, assertEquals } from "jsr:@std/assert@1";
import { decodeCbor, derToRawEcdsaSig } from "./appAttest.ts";

Deno.test("decodeCbor: map with text keys, uint and byte-string values", () => {
  // {"a": 1, "b": h'0203'}
  const bytes = new Uint8Array([0xa2, 0x61, 0x61, 0x01, 0x61, 0x62, 0x42, 0x02, 0x03]);
  const decoded = decodeCbor(bytes) as Record<string, unknown>;
  assertEquals(decoded.a, 1);
  assertEquals([...(decoded.b as Uint8Array)], [2, 3]);
});

Deno.test("decodeCbor: nested array + multi-byte length (uint16)", () => {
  // {"x": [1, 2, 3], "n": 256}
  const bytes = new Uint8Array([
    0xa2,
    0x61, 0x78, 0x83, 0x01, 0x02, 0x03, // "x": [1,2,3]
    0x61, 0x6e, 0x19, 0x01, 0x00, // "n": 256
  ]);
  const d = decodeCbor(bytes) as Record<string, unknown>;
  assertEquals(d.x, [1, 2, 3]);
  assertEquals(d.n, 256);
});

Deno.test("decodeCbor: mirrors App Attest attestation shape", () => {
  // {"fmt": "x", "authData": h'00'}  (subset of the real object)
  const bytes = new Uint8Array([
    0xa2,
    0x63, 0x66, 0x6d, 0x74, 0x61, 0x78, // "fmt": "x"
    0x68, 0x61, 0x75, 0x74, 0x68, 0x44, 0x61, 0x74, 0x61, 0x41, 0x00, // "authData": h'00'
  ]);
  const d = decodeCbor(bytes) as Record<string, unknown>;
  assertEquals(d.fmt, "x");
  assertEquals([...(d.authData as Uint8Array)], [0x00]);
});

Deno.test("derToRawEcdsaSig: round-trips a real Web Crypto P-256 signature", async () => {
  const kp = await crypto.subtle.generateKey(
    { name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"],
  ) as CryptoKeyPair;
  const ab = (u: Uint8Array): ArrayBuffer =>
    u.buffer.slice(u.byteOffset, u.byteOffset + u.byteLength) as ArrayBuffer;
  const msg = new TextEncoder().encode("attest me");
  // Web Crypto returns raw r||s; wrap it in DER, then convert back, and verify.
  const raw = new Uint8Array(
    await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, kp.privateKey, ab(msg)),
  );
  const der = rawToDer(raw);
  const back = derToRawEcdsaSig(der);
  assertEquals(back.length, 64);
  const ok = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" }, kp.publicKey, ab(back), ab(msg),
  );
  assert(ok, "re-derived raw signature must verify");
});

// Minimal raw(r||s) -> DER encoder, just for the test above.
function rawToDer(raw: Uint8Array): Uint8Array {
  const enc = (b: Uint8Array) => {
    let i = 0;
    while (i < b.length - 1 && b[i] === 0) i++;
    let v = b.subarray(i);
    if (v[0] & 0x80) v = new Uint8Array([0, ...v]);
    return new Uint8Array([0x02, v.length, ...v]);
  };
  const r = enc(raw.subarray(0, 32));
  const s = enc(raw.subarray(32, 64));
  return new Uint8Array([0x30, r.length + s.length, ...r, ...s]);
}
