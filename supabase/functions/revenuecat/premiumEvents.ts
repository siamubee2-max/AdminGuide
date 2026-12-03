// ─────────────────────────────────────────────────────────────────────────────
// AdminGuide — RevenueCat v1 webhook: pure validation + event mapping
// ─────────────────────────────────────────────────────────────────────────────
//
// This file holds every decision about *what* a webhook means. `index.ts` owns
// transport (auth, body cap, PostgREST write), so the mapping can be unit-tested
// without a network, a clock or a database.
//
// Storage contract (supabase/migrations/20260804_premium_scan_bypass.sql):
//   premium_entitlements(user_id UUID PRIMARY KEY, product TEXT,
//                        expires_at TIMESTAMPTZ, updated_at TIMESTAMPTZ)
//   is_premium(uid) := EXISTS(SELECT 1 ... WHERE user_id = uid AND expires_at > NOW())
//
// Event mapping:
//   grant  INITIAL_PURCHASE, RENEWAL, PRODUCT_CHANGE, UNCANCELLATION,
//          NON_RENEWING_PURCHASE, SUBSCRIPTION_EXTENDED,
//          TEMPORARY_ENTITLEMENT_GRANT
//          → upsert the row, expiry pushed to expiration_at_ms.
//   expire EXPIRATION → expires_at = now. The row is kept on purpose: is_premium
//          compares dates, and the last known product stays available for
//          support/debugging.
//   ignore CANCELLATION (still active until expiry), BILLING_ISSUE, TEST and
//          every unknown type → 200 with no write. RevenueCat retries non-2xx
//          and can disable a webhook that keeps failing, so "not interesting"
//          must never look like an error.
//
// Untrusted input warning: the body is attacker-influenced. Every field is
// narrowed here before index.ts builds a PostgREST payload, and nothing from
// the body is ever logged or echoed back verbatim.

/** RevenueCat event types that (re)grant or extend premium access. */
export const GRANT_EVENT_TYPES: readonly string[] = [
  "INITIAL_PURCHASE",
  "RENEWAL",
  "PRODUCT_CHANGE",
  "UNCANCELLATION",
  "NON_RENEWING_PURCHASE",
  "SUBSCRIPTION_EXTENDED",
  "TEMPORARY_ENTITLEMENT_GRANT",
];

/** Event type that ends access (access may already be over). */
export const EXPIRATION_EVENT_TYPE = "EXPIRATION";

/**
 * Event types acknowledged with 200 and no write:
 *  - CANCELLATION: auto-renew was turned off, access runs until expires_at.
 *  - BILLING_ISSUE: RevenueCat retries the charge; expiry/grace is signalled by
 *    EXPIRATION or SUBSCRIPTION_EXTENDED, so acting here would cut access early.
 *  - TEST: the dashboard's "send test event" button.
 */
export const IGNORED_EVENT_TYPES: readonly string[] = [
  "CANCELLATION",
  "BILLING_ISSUE",
  "TEST",
];

/** Matches the column width we are willing to store as a product id. */
export const MAX_PRODUCT_ID_LENGTH = 100;

/**
 * Supabase `auth.uid()` is a UUID, and RevenueCat must be configured with it
 * (`Purchases.configure(appUserID: auth.uid())`). RevenueCat also emits
 * non-UUID ids such as `$RCAnonymousID:...` for purchases made before the app
 * passes an id; those are rejected on purpose — there is no row they could
 * safely belong to.
 */
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Largest timestamp a JS `Date` can represent (+275760-09-13). */
const MAX_EPOCH_MS = 8_640_000_000_000_000;

/** What to write, once the payload has been validated. */
export type PremiumPlan =
  | {
    outcome: "grant";
    eventType: string;
    userId: string;
    product: string;
    /** ISO-8601 timestamp, from `expiration_at_ms`. */
    expiresAt: string;
  }
  | {
    outcome: "expire";
    eventType: string;
    userId: string;
    /** ISO-8601 timestamp: the handler's clock at receipt. */
    expiresAt: string;
  }
  | { outcome: "ignore"; eventType: string };

/**
 * `ok: false` means "answer 400, do not retry forever": the payload cannot be
 * mapped to a safe write. `eventType` is included, when known, for logging.
 */
export type PremiumPlanResult =
  | { ok: true; plan: PremiumPlan }
  | { ok: false; error: string; eventType?: string };

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function invalid(eventType: string | undefined, error: string): PremiumPlanResult {
  return eventType === undefined ? { ok: false, error } : { ok: false, error, eventType };
}

/**
 * Parse a raw request body. Returns `ok: false` for anything that is not a
 * single JSON object (malformed JSON, empty body, array, scalar).
 */
export function parseWebhookBody(raw: string): { ok: true; payload: Record<string, unknown> } | {
  ok: false;
  error: string;
} {
  if (raw.trim() === "") return { ok: false, error: "body is empty" };
  let value: unknown;
  try {
    value = JSON.parse(raw);
  } catch {
    return { ok: false, error: "body is not valid JSON" };
  }
  if (!isRecord(value)) return { ok: false, error: "body must be a JSON object" };
  return { ok: true, payload: value };
}

/**
 * Convert RevenueCat's `expiration_at_ms` into the ISO-8601 string PostgREST
 * accepts for a `timestamptz`, mirroring SQL `to_timestamp(ms / 1000)`.
 *
 * Returns null when the value cannot be a real expiry (missing, string, NaN,
 * Infinity, non-positive, beyond `Date`'s range) so the caller answers 400
 * instead of writing a bogus date.
 */
export function expiresAtFromMs(value: unknown): string | null {
  if (typeof value !== "number" || !Number.isFinite(value) || value <= 0 || value > MAX_EPOCH_MS) {
    return null;
  }
  const date = new Date(value);
  const time = date.getTime();
  return Number.isNaN(time) ? null : date.toISOString();
}

/**
 * Decide what a RevenueCat v1 webhook body should do.
 *
 * `now` exists only so tests can pin EXPIRATION's timestamp; production always
 * uses `Date.now()`.
 */
export function planPremiumSync(payload: unknown, now: number = Date.now()): PremiumPlanResult {
  if (!isRecord(payload)) return invalid(undefined, "body must be a JSON object");

  // RevenueCat sends api_version "1.0". Tolerate its absence (older deliveries)
  // and any future "1.x" minor, but refuse another major version rather than
  // silently misreading its events.
  if (payload.api_version !== undefined) {
    const version = payload.api_version;
    if (typeof version !== "string" || !version.startsWith("1.")) {
      return invalid(undefined, "unsupported api_version");
    }
  }

  const event = payload.event;
  if (!isRecord(event)) return invalid(undefined, "event must be a JSON object");
  if (typeof event.type !== "string") return invalid(undefined, "event.type must be a string");
  const eventType = event.type.trim();
  if (eventType === "") return invalid(undefined, "event.type must not be empty");

  // Ignore before validating anything else: a cancellation or an unknown type
  // must be acknowledged even if the rest of its payload is unexpected.
  if (
    IGNORED_EVENT_TYPES.includes(eventType) ||
    (!GRANT_EVENT_TYPES.includes(eventType) && eventType !== EXPIRATION_EVENT_TYPE)
  ) {
    return { ok: true, plan: { outcome: "ignore", eventType } };
  }

  const userId = event.app_user_id;
  if (typeof userId !== "string" || !UUID_PATTERN.test(userId)) {
    return invalid(eventType, "app_user_id must be a UUID");
  }

  if (eventType === EXPIRATION_EVENT_TYPE) {
    const nowMs = Number.isFinite(now) ? now : Date.now();
    // Expiry is per user, not per product: `is_premium` reads one row per user,
    // so an EXPIRATION for a superseded product ends the current entitlement
    // too. That matches the table's contract (product change overwrites the
    // row) and RevenueCat re-grants on the next successful renewal.
    return {
      ok: true,
      plan: { outcome: "expire", eventType, userId, expiresAt: new Date(nowMs).toISOString() },
    };
  }

  // Granting event: the row must end up with a real product and a real expiry.
  const productId = event.product_id;
  if (typeof productId !== "string") {
    return invalid(eventType, "product_id must be a non-empty string");
  }
  const product = productId.trim();
  if (product.length === 0 || product.length > MAX_PRODUCT_ID_LENGTH) {
    return invalid(eventType, `product_id must be 1-${MAX_PRODUCT_ID_LENGTH} characters`);
  }

  const expiresAt = expiresAtFromMs(event.expiration_at_ms);
  if (expiresAt === null) {
    return invalid(eventType, "expiration_at_ms must be a finite epoch timestamp in milliseconds");
  }

  return { ok: true, plan: { outcome: "grant", eventType, userId, product, expiresAt } };
}
