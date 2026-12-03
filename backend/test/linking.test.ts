import { beforeEach, describe, expect, it } from "bun:test";
import type { SeniorConfig } from "../src/routes/linking";

// This suite exercises the in-memory fallback, so Supabase must be absent
// *before* the modules capture their configuration at import time. Bun loads
// .env files automatically, hence the explicit delete.
delete process.env.SUPABASE_URL;
delete process.env.SUPABASE_SERVICE_ROLE_KEY;

// Deterministic app-key auth instead of the permissive dev fallback.
const TEST_APP_KEY = "test-app-key-0123456789";
process.env.APP_API_KEY = TEST_APP_KEY;

// Dynamic imports so the env above is in place first. `src/index.ts` mounts the
// real middleware (appKeyAuth, rate limit) and routes; we drive it through
// `app.fetch`, i.e. the exact request path Bun serves in production.
const { default: server } = await import("../src/index");
const {
  MAX_ACTIVE_CODES,
  createLinkingCode,
  countActiveLinkingCodes,
  getLinkingCode,
  resetLinkingCodesForTests,
  seedLinkingCodeForTests,
} = await import("../src/routes/linking");

// ─── Helpers ────────────────────────────────────────────────────────────────

const SENIOR_CONFIG: SeniorConfig = {
  prenom: "Jeanne",
  avatar: "avatar_1",
  fontSize: "large",
  notifications: true,
  voiceSpeed: 1.25,
};

interface GenerateBody {
  success: boolean;
  code: string;
  expiresAt: number;
  expiresIn: string;
}

interface ValidateBody {
  success: boolean;
  helperName: string;
  helperPhone?: string;
  seniorConfig?: SeniorConfig;
}

interface StatusBody {
  success: boolean;
  code: string;
  helperName: string;
  isLinked: boolean;
  linkedAt?: number;
  expiresAt: number;
  seniorConfig?: SeniorConfig;
}

interface ErrorBody {
  error: string;
}

function request(path: string, init: { method?: string; body?: string } = {}): Request {
  return new Request(`http://localhost${path}`, {
    method: init.method ?? "GET",
    headers: { "content-type": "application/json", "X-App-Key": TEST_APP_KEY },
    body: init.body,
  });
}

async function postJson(path: string, body: unknown): Promise<Response> {
  return await server.fetch(
    request(path, { method: "POST", body: JSON.stringify(body) })
  );
}

async function getJson(path: string): Promise<Response> {
  return await server.fetch(request(path));
}

// Every test starts from an empty Map: the fallback has no other reset path.
beforeEach(() => {
  resetLinkingCodesForTests();
});

// ─── Tests ──────────────────────────────────────────────────────────────────

describe("linking routes (in-memory fallback)", () => {
  it("generates a code, then validate links it and status reflects it", async () => {
    const generated = await postJson("/api/linking/generate", {
      helperName: "Marie",
      helperPhone: "+33612345678",
      seniorConfig: SENIOR_CONFIG,
    });
    expect(generated.status).toBe(200);

    const created = (await generated.json()) as GenerateBody;
    expect(created.success).toBe(true);
    expect(created.code).toMatch(/^\d{6}$/);
    expect(created.expiresIn).toBe("24 heures");
    expect(typeof created.expiresAt).toBe("number");
    expect(created.expiresAt).toBeGreaterThan(Date.now());

    const beforeLink = await getJson(`/api/linking/status/${created.code}`);
    expect(beforeLink.status).toBe(200);
    const before = (await beforeLink.json()) as StatusBody;
    expect(before.success).toBe(true);
    expect(before.code).toBe(created.code);
    expect(before.helperName).toBe("Marie");
    expect(before.isLinked).toBe(false);
    expect(before.expiresAt).toBe(created.expiresAt);
    expect(before.seniorConfig).toEqual(SENIOR_CONFIG);
    // Optional fields that were never set are omitted, not sent as null.
    expect(before).not.toHaveProperty("linkedAt");

    const validated = await postJson("/api/linking/validate", {
      code: created.code,
      seniorDeviceId: "device-1",
    });
    expect(validated.status).toBe(200);
    expect(await validated.json()).toEqual({
      success: true,
      helperName: "Marie",
      helperPhone: "+33612345678",
      seniorConfig: SENIOR_CONFIG,
    });

    const afterLink = await getJson(`/api/linking/status/${created.code}`);
    expect(afterLink.status).toBe(200);
    const after = (await afterLink.json()) as StatusBody;
    expect(after.success).toBe(true);
    expect(after.isLinked).toBe(true);
    expect(typeof after.linkedAt).toBe("number");
    expect(after.expiresAt).toBe(created.expiresAt);

    const stored = await getLinkingCode(created.code);
    expect(stored?.seniorDeviceId).toBe("device-1");
    expect(stored?.linkedAt).toBe(after.linkedAt);
  });

  it("updates the senior config of an existing code", async () => {
    const generated = await postJson("/api/linking/generate", {
      helperName: "Marie",
    });
    const created = (await generated.json()) as GenerateBody;

    const updatedConfig: SeniorConfig = { ...SENIOR_CONFIG, fontSize: "xlarge" };
    const updated = await postJson("/api/linking/update-config", {
      code: created.code,
      seniorConfig: updatedConfig,
    });
    expect(updated.status).toBe(200);
    expect(await updated.json()).toEqual({
      success: true,
      message: "Configuration mise à jour",
    });

    const status = await getJson(`/api/linking/status/${created.code}`);
    const body = (await status.json()) as StatusBody;
    expect(body.seniorConfig).toEqual(updatedConfig);
  });

  it("omits optional fields that were never provided", async () => {
    const generated = await postJson("/api/linking/generate", {
      helperName: "Marie",
    });
    const created = (await generated.json()) as GenerateBody;

    const validated = await postJson("/api/linking/validate", {
      code: created.code,
    });
    expect(validated.status).toBe(200);
    // No helperPhone / seniorConfig keys at all — same shape as before.
    expect(await validated.json()).toEqual({ success: true, helperName: "Marie" });
  });

  it("rejects malformed payloads with 400", async () => {
    const shortCode = await postJson("/api/linking/validate", {
      code: "12345",
      seniorDeviceId: "device-1",
    });
    expect(shortCode.status).toBe(400);
    expect(await shortCode.json()).toEqual({ error: "Invalid payload" });

    // Zod schemas are `.strict()`: unknown keys must not be silently accepted.
    const extraField = await postJson("/api/linking/generate", {
      helperName: "Marie",
      role: "admin",
    });
    expect(extraField.status).toBe(400);
    expect(await extraField.json()).toEqual({ error: "Invalid payload" });

    const badStatusParam = await getJson("/api/linking/status/not-a-code");
    expect(badStatusParam.status).toBe(400);
    expect(await badStatusParam.json()).toEqual({ error: "Code invalide" });
  });

  it("returns 404 for an unknown code", async () => {
    const validated = await postJson("/api/linking/validate", {
      code: "000000",
    });
    expect(validated.status).toBe(404);
    expect(await validated.json()).toEqual({ error: "Code invalide" });

    const updated = await postJson("/api/linking/update-config", {
      code: "000000",
      seniorConfig: SENIOR_CONFIG,
    });
    expect(updated.status).toBe(404);
    expect(await updated.json()).toEqual({ error: "Code invalide ou expiré" });

    const status = await getJson("/api/linking/status/000000");
    expect(status.status).toBe(404);
    expect(await status.json()).toEqual({ error: "Code invalide" });
  });

  it("returns 410 for an expired code and deletes it", async () => {
    const expiredAt = Date.now() - 1;

    seedLinkingCodeForTests("111111", { expiresAt: expiredAt });
    const validated = await postJson("/api/linking/validate", {
      code: "111111",
    });
    expect(validated.status).toBe(410);
    expect(await validated.json()).toEqual({ error: "Code expiré" });
    expect(await getLinkingCode("111111")).toBeNull();

    seedLinkingCodeForTests("222222", { expiresAt: expiredAt });
    const updated = await postJson("/api/linking/update-config", {
      code: "222222",
      seniorConfig: SENIOR_CONFIG,
    });
    expect(updated.status).toBe(410);
    expect(((await updated.json()) as ErrorBody).error).toBe("Code expiré");
    expect(await getLinkingCode("222222")).toBeNull();

    seedLinkingCodeForTests("333333", { expiresAt: expiredAt });
    const status = await getJson("/api/linking/status/333333");
    expect(status.status).toBe(410);
    expect(await status.json()).toEqual({ error: "Code expiré" });
    expect(await getLinkingCode("333333")).toBeNull();
  });

  it("enforces MAX_ACTIVE_CODES on live codes only", async () => {
    for (let i = 0; i < MAX_ACTIVE_CODES; i += 1) {
      seedLinkingCodeForTests(String(i).padStart(6, "0"));
    }
    expect(await countActiveLinkingCodes()).toBe(MAX_ACTIVE_CODES);
    expect(await createLinkingCode({ helperName: "Marie" })).toBeNull();

    // One code below the cap, plus expired rows that must not count.
    resetLinkingCodesForTests();
    for (let i = 0; i < MAX_ACTIVE_CODES - 1; i += 1) {
      seedLinkingCodeForTests(String(i).padStart(6, "0"));
    }
    const expiredAt = Date.now() - 1;
    seedLinkingCodeForTests("999990", { expiresAt: expiredAt });
    seedLinkingCodeForTests("999991", { expiresAt: expiredAt });

    const created = await createLinkingCode({ helperName: "Marie" });
    expect(created).not.toBeNull();
    expect(created?.code).toMatch(/^\d{6}$/);
    expect(await countActiveLinkingCodes()).toBe(MAX_ACTIVE_CODES);

    // Back at the cap: refused, and the expired rows were pruned under pressure.
    expect(await createLinkingCode({ helperName: "Marie" })).toBeNull();
    expect(await getLinkingCode("999990")).toBeNull();
    expect(await getLinkingCode("999991")).toBeNull();
  });
});
