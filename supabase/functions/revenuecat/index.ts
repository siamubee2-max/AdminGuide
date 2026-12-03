// ─────────────────────────────────────────────────────────────────────────────
// AdminGuide — RevenueCat webhook Edge Function (Deno / Supabase)
// ─────────────────────────────────────────────────────────────────────────────
//
// POST /functions/v1/revenuecat
//
// Populates `premium_entitlements`, the table `consume_scan()` reads through
// `is_premium()`. Until this function is deployed, the migration's comment
// holds true ("webhook to be deployed") and a paying subscriber is still
// throttled by the free scan quota.
//
// Auth: RevenueCat cannot send a Supabase JWT, so the function is deployed with
// `--no-verify-jwt` and authenticates the caller with a shared secret carried
// in the `Authorization` header, compared in constant time against
// REVENUECAT_WEBHOOK_AUTH. FAIL CLOSED: an unset secret disables the function
// (503) rather than leaving a write path into the premium table open.
//
// Deploy:
//   supabase functions deploy revenuecat --no-verify-jwt
//   supabase secrets set REVENUECAT_WEBHOOK_AUTH="$(openssl rand -hex 32)"
//   (SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are injected by the runtime.)
// Then set the RevenueCat webhook URL to
//   https://<project-ref>.supabase.co/functions/v1/revenuecat
// and its Authorization header to `Bearer <REVENUECAT_WEBHOOK_AUTH>` (the bare
// secret is accepted too, since the dashboard field is a literal value).
//
// Status codes are chosen for RevenueCat's retry policy (non-2xx is retried,
// and a webhook that keeps failing can be disabled):
//   200  grant/expire written, or the event is deliberately ignored
//   400  payload cannot be mapped (a retry cannot fix a malformed body)
//   401  missing/wrong secret          405  method is not POST
//   413  body over 64 KiB              502  PostgREST write failed (retry wanted)
//   503  REVENUECAT_WEBHOOK_AUTH or the Supabase service credentials are unset
//
// Logging: event type + outcome, plus a truncated user id. The raw body, the
// shared secret and the full user id are never logged. PostgREST error bodies
// are not logged either — they can echo row values.

import {
  parseWebhookBody,
  planPremiumSync,
  type PremiumPlan,
} from "./premiumEvents.ts";

const REVENUECAT_WEBHOOK_AUTH = Deno.env.get("REVENUECAT_WEBHOOK_AUTH");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

// Reject oversized bodies before buffering them (DoS guard). A real RevenueCat
// v1 event is a few KB; 64 KiB is generous and bounds this function's memory.
const MAX_BODY_BYTES = 64 * 1024;

// Every outbound call must be bounded: a hung PostgREST socket would otherwise
// keep the function alive until the platform timeout.
const UPSTREAM_TIMEOUT_MS = 10_000;

const TABLE_PATH = "/rest/v1/premium_entitlements";

type WritablePlan = Exclude<PremiumPlan, { outcome: "ignore" }>;

function json(
  body: unknown,
  status = 200,
  headers: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...headers },
  });
}

// Constant-time secret comparison via SHA-256 digests (avoids length & timing
// leaks). Same helper as `supabase/functions/ai/index.ts`.
async function secretsMatch(provided: string, expected: string): Promise<boolean> {
  const enc = new TextEncoder();
  const [a, b] = await Promise.all([
    crypto.subtle.digest("SHA-256", enc.encode(provided)),
    crypto.subtle.digest("SHA-256", enc.encode(expected)),
  ]);
  const av = new Uint8Array(a);
  const bv = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < av.length; i++) diff |= av[i] ^ bv[i];
  return diff === 0;
}

/**
 * Accept either the bare shared secret or `Bearer <secret>`: RevenueCat's
 * dashboard "Authorization header" field stores a literal value, so both
 * spellings are common. Both candidates are always compared (no early exit) so
 * timing does not reveal which form matched.
 */
async function authorized(header: string | null, secret: string): Promise<boolean> {
  if (!header) return false;
  const bearer = /^Bearer\s+(.+)$/i.exec(header);
  const candidates = bearer ? [header, bearer[1]] : [header];
  let matched = false;
  for (const candidate of candidates) {
    if (await secretsMatch(candidate, secret)) matched = true;
  }
  return matched;
}

/**
 * Read the request body with a hard byte cap. Returns null when the body is too
 * large, whether that is declared up front or only discovered mid-stream.
 */
async function readBodyCapped(req: Request, maxBytes: number): Promise<Uint8Array | null> {
  const declared = Number(req.headers.get("Content-Length") ?? "");
  if (Number.isFinite(declared) && declared > maxBytes) return null;

  const body = req.body;
  if (!body) return new Uint8Array(0);

  const reader = body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel().catch(() => {});
      return null;
    }
    chunks.push(value);
  }

  const bytes = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return bytes;
}

/** UUIDs are random; a short prefix correlates log lines without identifying anyone. */
function maskUserId(userId: string): string {
  return `${userId.slice(0, 8)}…`;
}

function restUrl(supabaseUrl: string, query: string): string {
  return `${supabaseUrl.replace(/\/+$/, "")}${TABLE_PATH}?${query}`;
}

function restHeaders(serviceRoleKey: string): Record<string, string> {
  // The service role bypasses RLS — premium_entitlements has no client write
  // policy on purpose. `apikey` is required by PostgREST in addition to the
  // bearer token.
  return {
    apikey: serviceRoleKey,
    Authorization: `Bearer ${serviceRoleKey}`,
    "Content-Type": "application/json",
  };
}

type WriteOutcome =
  | { ok: true }
  | { ok: false; reason: "http"; status: number }
  | { ok: false; reason: "network"; errorName: string };

/**
 * Apply a validated plan through PostgREST.
 *
 * grant  → POST with `on_conflict=user_id` + `Prefer: resolution=merge-duplicates`
 *          (an upsert: a renewal pushes the same row's expiry forward).
 * expire → PATCH filtered on the user, never an upsert: an EXPIRATION must not
 *          create a row for a user we never granted, since the product is
 *          unknown. Matching zero rows is a success, not an error.
 */
async function writeEntitlement(
  plan: WritablePlan,
  supabaseUrl: string,
  serviceRoleKey: string,
): Promise<WriteOutcome> {
  const headers = restHeaders(serviceRoleKey);
  const signal = AbortSignal.timeout(UPSTREAM_TIMEOUT_MS);

  try {
    const response = plan.outcome === "grant"
      ? await fetch(restUrl(supabaseUrl, "on_conflict=user_id"), {
        method: "POST",
        signal,
        headers: { ...headers, Prefer: "resolution=merge-duplicates" },
        body: JSON.stringify({
          user_id: plan.userId,
          product: plan.product,
          expires_at: plan.expiresAt,
          // The column defaults to NOW() on insert only; keep it meaningful on
          // renewals too.
          updated_at: new Date().toISOString(),
        }),
      })
      : await fetch(restUrl(supabaseUrl, `user_id=eq.${encodeURIComponent(plan.userId)}`), {
        method: "PATCH",
        signal,
        headers,
        body: JSON.stringify({ expires_at: plan.expiresAt, updated_at: plan.expiresAt }),
      });

    if (!response.ok) return { ok: false, reason: "http", status: response.status };
    return { ok: true };
  } catch (error) {
    // Deliberately no message/stack: a fetch failure can embed the request URL,
    // and the PATCH URL contains the full user id. `name` is safe.
    return { ok: false, reason: "network", errorName: error instanceof Error ? error.name : "Error" };
  }
}

async function handleWebhook(req: Request): Promise<Response> {
  // POST only: RevenueCat always posts, and no browser/CORS preflight is needed.
  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405, { Allow: "POST" });
  }

  // FAIL CLOSED: a missing secret disables the function instead of opening a
  // service-role write path to premium_entitlements.
  if (!REVENUECAT_WEBHOOK_AUTH) {
    console.error("[RevenueCat] REVENUECAT_WEBHOOK_AUTH is not configured — refusing all requests");
    return json({ error: "Service unavailable" }, 503);
  }
  if (!(await authorized(req.headers.get("Authorization"), REVENUECAT_WEBHOOK_AUTH))) {
    console.warn("[RevenueCat] rejected request: missing or invalid Authorization header");
    return json({ error: "Unauthorized" }, 401);
  }

  // Without these we cannot write at all; fail before parsing so RevenueCat
  // retries once the deployment is fixed.
  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    console.error("[RevenueCat] SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY missing — cannot record entitlement");
    return json({ error: "Service unavailable" }, 503);
  }

  const bytes = await readBodyCapped(req, MAX_BODY_BYTES);
  if (bytes === null) {
    console.warn(`[RevenueCat] rejected request: body exceeds ${MAX_BODY_BYTES / 1024} KiB`);
    return json({ error: "Payload too large" }, 413);
  }

  let rawBody: string;
  try {
    rawBody = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
  } catch {
    console.warn("[RevenueCat] rejected request: body is not valid UTF-8");
    return json({ error: "Invalid JSON body" }, 400);
  }

  const parsed = parseWebhookBody(rawBody);
  if (!parsed.ok) {
    // Never log the body itself: it carries the full app_user_id.
    console.warn(`[RevenueCat] rejected request: ${parsed.error}`);
    return json({ error: "Invalid JSON body", code: "invalid_body" }, 400);
  }

  const planned = planPremiumSync(parsed.payload);
  if (!planned.ok) {
    console.warn(
      `[RevenueCat] event=${planned.eventType ?? "unknown"} outcome=rejected reason="${planned.error}"`,
    );
    return json({ error: planned.error, code: "invalid_event" }, 400);
  }

  const plan = planned.plan;
  if (plan.outcome === "ignore") {
    // Unknown and non-granting events must answer 200 quickly: a non-2xx makes
    // RevenueCat retry and, eventually, disable the webhook.
    console.log(`[RevenueCat] event=${plan.eventType} outcome=ignored`);
    return json({ ok: true, ignored: true });
  }

  const write = await writeEntitlement(plan, SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
  if (!write.ok) {
    const detail = write.reason === "http" ? `status=${write.status}` : `network=${write.errorName}`;
    console.error(`[RevenueCat] event=${plan.eventType} outcome=write_failed ${detail}`);
    return json({ error: "Entitlement write failed" }, 502);
  }

  console.log(
    `[RevenueCat] event=${plan.eventType} outcome=${plan.outcome} user=${maskUserId(plan.userId)} expires=${plan.expiresAt}`,
  );
  return json({ ok: true, outcome: plan.outcome });
}

Deno.serve(async (req) => {
  try {
    return await handleWebhook(req);
  } catch (error) {
    // Log the class only: messages and stacks are not needed for a 500 and can
    // carry request details.
    console.error(`[RevenueCat] unhandled error (${error instanceof Error ? error.name : "unknown"})`);
    return json({ error: "Internal error" }, 500);
  }
});
