// Tests for the RevenueCat → premium_entitlements mapping.
//
// Run: deno test supabase/functions/revenuecat/premiumEvents_test.ts
//
// These cover the contract the webhook must honour: every granting type writes
// an upsert, EXPIRATION only pushes the date, and everything else (cancellation,
// billing issue, test traffic, unknown types) is a fast 200 with no write.
// Malformed identifiers, products and payloads are rejected instead of being
// written to a table `is_premium()` trusts.
import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  EXPIRATION_EVENT_TYPE,
  expiresAtFromMs,
  GRANT_EVENT_TYPES,
  MAX_PRODUCT_ID_LENGTH,
  parseWebhookBody,
  planPremiumSync,
} from "./premiumEvents.ts";

const USER_ID = "6f1c5e2a-3b4d-4e5f-8a9b-0c1d2e3f4a5b";
const PRODUCT_ID = "com.adminguide.monadmin.essential.monthly";
const EXPIRY_MS = 1_735_689_600_000; // 2025-01-01T00:00:00.000Z
const EXPIRY_ISO = "2025-01-01T00:00:00.000Z";

function webhook(
  event: Record<string, unknown>,
  apiVersion: unknown = "1.0",
): Record<string, unknown> {
  return { api_version: apiVersion, event };
}

function grantEvent(
  overrides: Record<string, unknown> = {},
  type = "INITIAL_PURCHASE",
): Record<string, unknown> {
  return {
    type,
    app_user_id: USER_ID,
    product_id: PRODUCT_ID,
    expiration_at_ms: EXPIRY_MS,
    ...overrides,
  };
}

Deno.test("grant event types are exactly the contract list", () => {
  assertEquals([...GRANT_EVENT_TYPES].sort(), [
    "INITIAL_PURCHASE",
    "NON_RENEWING_PURCHASE",
    "PRODUCT_CHANGE",
    "RENEWAL",
    "SUBSCRIPTION_EXTENDED",
    "TEMPORARY_ENTITLEMENT_GRANT",
    "UNCANCELLATION",
  ].sort());
  assertEquals(GRANT_EVENT_TYPES.length, 7);
});

Deno.test("every granting type upserts the product with the converted expiry", () => {
  for (const type of GRANT_EVENT_TYPES) {
    const result = planPremiumSync(webhook(grantEvent({}, type)));
    assert(result.ok, `${type} should be accepted`);
    assert(result.plan.outcome === "grant", `${type} should grant`);
    assertEquals(result.plan.eventType, type);
    assertEquals(result.plan.userId, USER_ID);
    assertEquals(result.plan.product, PRODUCT_ID);
    assertEquals(result.plan.expiresAt, EXPIRY_ISO);
  }
});

Deno.test("EXPIRATION sets expires_at to now and keeps the row", () => {
  const now = 1_767_225_600_000; // 2026-01-01T00:00:00.000Z
  const result = planPremiumSync(
    webhook({ type: EXPIRATION_EVENT_TYPE, app_user_id: USER_ID, product_id: PRODUCT_ID }),
    now,
  );
  assert(result.ok);
  assert(result.plan.outcome === "expire");
  assertEquals(result.plan.eventType, EXPIRATION_EVENT_TYPE);
  assertEquals(result.plan.userId, USER_ID);
  assertEquals(result.plan.expiresAt, "2026-01-01T00:00:00.000Z");
  // An expiry updates the date; it must not invent a product or delete the row.
  assertEquals("product" in result.plan, false);

  const rejected = planPremiumSync(webhook({ type: EXPIRATION_EVENT_TYPE, app_user_id: "nope" }));
  assert(!rejected.ok);
  assert(rejected.error.includes("UUID"));
});

Deno.test("CANCELLATION, BILLING_ISSUE and TEST are acknowledged without a write", () => {
  for (const type of ["CANCELLATION", "BILLING_ISSUE", "TEST"]) {
    const result = planPremiumSync(webhook(grantEvent({}, type)));
    assert(result.ok, `${type} should be acknowledged`);
    assertEquals(result.plan, { outcome: "ignore", eventType: type });
  }
});

Deno.test("unknown event types are acknowledged without a write", () => {
  const result = planPremiumSync(webhook(grantEvent({}, "SOMETHING_NEW")));
  assert(result.ok);
  assertEquals(result.plan, { outcome: "ignore", eventType: "SOMETHING_NEW" });
});

Deno.test("ignored events pass even when the rest of the payload is incomplete", () => {
  // RevenueCat retries non-2xx and can disable a webhook that keeps failing, so
  // a cancellation must never be turned into a 400 by missing grant fields.
  const result = planPremiumSync(webhook({ type: "CANCELLATION" }));
  assert(result.ok);
  assertEquals(result.plan, { outcome: "ignore", eventType: "CANCELLATION" });
});

Deno.test("unrelated RevenueCat v1 fields are ignored", () => {
  const result = planPremiumSync(webhook({
    type: "INITIAL_PURCHASE",
    id: "evt_123",
    app_user_id: USER_ID,
    original_app_user_id: USER_ID,
    product_id: PRODUCT_ID,
    expiration_at_ms: EXPIRY_MS,
    event_timestamp_ms: 1_735_689_000_000,
    store: "APP_STORE",
    environment: "PRODUCTION",
    entitlement_ids: ["premium"],
    period_type: "NORMAL",
  }));
  assert(result.ok);
  assert(result.plan.outcome === "grant");
});

Deno.test("app_user_id must be a UUID", () => {
  const rejected = [
    "$RCAnonymousID:0f1e2d3c",
    "not-a-uuid",
    "",
    "6f1c5e2a3b4d4e5f8a9b0c1d2e3f4a5b",
    42,
    undefined,
  ];
  for (const appUserId of rejected) {
    const result = planPremiumSync(webhook(grantEvent({ app_user_id: appUserId })));
    assert(!result.ok, `app_user_id ${String(appUserId)} should be rejected`);
    assert(result.error.includes("UUID"));
  }
});

Deno.test("product_id must be a non-empty string", () => {
  for (const productId of [undefined, null, "", "   ", 7]) {
    const result = planPremiumSync(webhook(grantEvent({ product_id: productId })));
    assert(!result.ok, `product_id ${String(productId)} should be rejected`);
    assert(result.error.includes("product_id"));
  }
});

Deno.test(`product_id longer than ${MAX_PRODUCT_ID_LENGTH} characters is rejected`, () => {
  const atLimit = planPremiumSync(
    webhook(grantEvent({ product_id: "p".repeat(MAX_PRODUCT_ID_LENGTH) })),
  );
  assert(atLimit.ok);
  assert(atLimit.plan.outcome === "grant");
  assertEquals(atLimit.plan.product.length, MAX_PRODUCT_ID_LENGTH);

  const overLimit = planPremiumSync(
    webhook(grantEvent({ product_id: "p".repeat(MAX_PRODUCT_ID_LENGTH + 1) })),
  );
  assert(!overLimit.ok);
  assert(overLimit.error.includes("product_id"));
});

Deno.test("product_id is stored trimmed", () => {
  const result = planPremiumSync(webhook(grantEvent({ product_id: `  ${PRODUCT_ID}  ` })));
  assert(result.ok);
  assert(result.plan.outcome === "grant");
  assertEquals(result.plan.product, PRODUCT_ID);
});

Deno.test("expiration_at_ms must be a usable epoch timestamp", () => {
  const rejected = [
    undefined,
    "1735689600000",
    0,
    -1,
    Number.NaN,
    Number.POSITIVE_INFINITY,
    1e300,
  ];
  for (const value of rejected) {
    const result = planPremiumSync(webhook(grantEvent({ expiration_at_ms: value })));
    assert(!result.ok, `expiration_at_ms ${String(value)} should be rejected`);
    assert(result.error.includes("expiration_at_ms"));
  }
});

Deno.test("expiresAtFromMs mirrors to_timestamp(ms / 1000)", () => {
  assertEquals(expiresAtFromMs(EXPIRY_MS), EXPIRY_ISO);
  assertEquals(expiresAtFromMs(EXPIRY_MS + 250), "2025-01-01T00:00:00.250Z");
  assertEquals(expiresAtFromMs(null), null);
  assertEquals(expiresAtFromMs("1735689600000"), null);
});

Deno.test("the body must be a single JSON object", () => {
  for (const raw of ["", "   ", "not json", '{"api_version":', "[]", "42", "null", '"text"']) {
    const parsed = parseWebhookBody(raw);
    assertEquals(parsed.ok, false, `${JSON.stringify(raw)} should not parse`);
  }

  const parsed = parseWebhookBody('{"api_version":"1.0","event":{"type":"TEST"}}');
  assert(parsed.ok);
});

Deno.test("unsupported api_version is rejected, absent version tolerated", () => {
  const unsupported = planPremiumSync({ api_version: "2.0", event: { type: "TEST" } });
  assert(!unsupported.ok);
  assert(unsupported.error.includes("api_version"));

  const notAString = planPremiumSync({ api_version: 1, event: { type: "TEST" } });
  assert(!notAString.ok);

  const absent = planPremiumSync({ event: { type: "TEST" } });
  assert(absent.ok);
  assertEquals(absent.plan.outcome, "ignore");

  // Any future 1.x minor stays compatible.
  const minor = planPremiumSync({ api_version: "1.1", event: { type: "TEST" } });
  assert(minor.ok);
});
