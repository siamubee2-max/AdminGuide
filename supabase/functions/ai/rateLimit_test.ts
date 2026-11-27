// Tests du rate limiter (audit 27/11/2026, finding H1).
// Exécution : deno test supabase/functions/ai/rateLimit_test.ts
import { assertEquals } from "jsr:@std/assert@1";
import { RateLimiter, clientKey, limitsFromEnv, userKeyFromAuth } from "./rateLimit.ts";

Deno.test("autorise max requêtes puis refuse dans la même fenêtre", () => {
  const limiter = new RateLimiter({ windowMs: 60_000, max: 3 });
  const now = 1_000_000;
  assertEquals(limiter.hit("ip:1.2.3.4", now).allowed, true);
  assertEquals(limiter.hit("ip:1.2.3.4", now).allowed, true);
  assertEquals(limiter.hit("ip:1.2.3.4", now).allowed, true);
  const refused = limiter.hit("ip:1.2.3.4", now);
  assertEquals(refused.allowed, false);
  assertEquals(refused.remaining, 0);
  assertEquals(refused.retryAfterSeconds, 60);
});

Deno.test("clés indépendantes et remise à zéro après expiration", () => {
  const limiter = new RateLimiter({ windowMs: 60_000, max: 1 });
  const now = 1_000_000;
  assertEquals(limiter.hit("ip:a", now).allowed, true);
  assertEquals(limiter.hit("ip:b", now).allowed, true);
  assertEquals(limiter.hit("ip:a", now).allowed, false);
  // fenêtre suivante
  assertEquals(limiter.hit("ip:a", now + 60_001).allowed, true);
});

Deno.test("prune supprime les fenêtres échues", () => {
  const limiter = new RateLimiter({ windowMs: 1_000, max: 1 });
  limiter.hit("ip:a", 0);
  assertEquals(limiter.size, 1);
  limiter.prune(1_001);
  assertEquals(limiter.size, 0);
});

Deno.test("clientKey préfère x-forwarded-for puis x-real-ip", () => {
  const forwarded = new Request("https://x.test", {
    headers: { "x-forwarded-for": "203.0.113.9, 10.0.0.1" },
  });
  assertEquals(clientKey(forwarded), "ip:203.0.113.9");

  const realIp = new Request("https://x.test", { headers: { "x-real-ip": "198.51.100.7" } });
  assertEquals(clientKey(realIp), "ip:198.51.100.7");

  assertEquals(clientKey(new Request("https://x.test")), "ip:unknown");
});

/** Construit un JWT factice (signature bidon) : on ne teste que le décodage. */
function fakeJwt(payload: Record<string, unknown>): string {
  const encode = (value: Record<string, unknown>): string =>
    btoa(JSON.stringify(value)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `${encode({ alg: "none" })}.${encode(payload)}.signature`;
}

Deno.test("userKeyFromAuth extrait sub, ignore les entrées invalides", () => {
  assertEquals(userKeyFromAuth(`Bearer ${fakeJwt({ sub: "abc-123" })}`), "user:abc-123");
  assertEquals(userKeyFromAuth(`Bearer ${fakeJwt({ role: "anon" })}`), null);
  assertEquals(userKeyFromAuth("Bearer not-a-jwt"), null);
  assertEquals(userKeyFromAuth(null), null);
});

Deno.test("limitsFromEnv applique les défauts et ignore les valeurs absurdes", () => {
  assertEquals(limitsFromEnv(() => undefined), { ipPerMinute: 30, userPerMinute: 10 });
  assertEquals(
    limitsFromEnv((name) =>
      name === "RATE_LIMIT_IP_PER_MIN" ? "5" : name === "RATE_LIMIT_USER_PER_MIN" ? "2" : undefined,
    ),
    { ipPerMinute: 5, userPerMinute: 2 },
  );
  assertEquals(
    limitsFromEnv((name) => (name === "RATE_LIMIT_IP_PER_MIN" ? "nope" : undefined)),
    { ipPerMinute: 30, userPerMinute: 10 },
  );
});
