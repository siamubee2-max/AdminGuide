import { Hono } from "hono";
import { randomInt } from "node:crypto";
import { z } from "zod";
import type { SupabaseClient } from "@supabase/supabase-js";
import { getSupabase, isSupabaseConfigured } from "../lib/supabase";

const linkingRouter = new Hono();

// ─── Validation schemas ─────────────────────────────────────────────────────
// Every payload is validated with Zod: linking codes gate access to personal
// data (helper name/phone, senior profile), so nothing unvalidated is stored.

const seniorConfigSchema = z
  .object({
    prenom: z.string().min(1).max(100),
    avatar: z.string().max(100),
    fontSize: z.enum(["normal", "large", "xlarge"]),
    notifications: z.boolean(),
    voiceSpeed: z.number().min(0.25).max(3),
  })
  .strict();

const codeSchema = z.string().regex(/^\d{6}$/, "code must be 6 digits");

const generateSchema = z
  .object({
    helperName: z.string().min(1).max(100),
    helperPhone: z.string().max(40).optional(),
    seniorConfig: seniorConfigSchema.optional(),
  })
  .strict();

const updateConfigSchema = z
  .object({
    code: codeSchema,
    seniorConfig: seniorConfigSchema,
  })
  .strict();

const validateSchema = z
  .object({
    code: codeSchema,
    seniorDeviceId: z.string().max(128).optional(),
  })
  .strict();

function parseBody<T>(schema: z.ZodType<T>, body: unknown): T | null {
  const parsed = schema.safeParse(body);
  return parsed.success ? parsed.data : null;
}

export type SeniorConfig = z.infer<typeof seniorConfigSchema>;
export type GenerateInput = z.infer<typeof generateSchema>;

// ─── Store ──────────────────────────────────────────────────────────────────
//
// Codes live in Postgres (`public.linking_codes`) when Supabase is configured,
// so they survive a restart and are shared by every instance. When Supabase is
// not configured (local dev, tests) the original in-memory Map is kept as a
// working fallback — same behaviour, nothing persisted.

interface LinkingCode {
  code: string;
  helperName: string;
  helperPhone?: string;
  seniorConfig?: SeniorConfig;
  createdAt: number;
  expiresAt: number;
  linkedAt?: number;
  seniorDeviceId?: string;
}

const linkingCodes = new Map<string, LinkingCode>();

// Hard cap on live codes so an abusive caller can't grow the store without
// bound. Counted on live (non-expired) rows, not on raw table/Map size.
export const MAX_ACTIVE_CODES = 10_000;

// Codes are valid for 24 hours.
export const LINKING_CODE_TTL_MS = 24 * 60 * 60 * 1000;

const LINKING_CODES_TABLE = "linking_codes";
// Postgres unique_violation — the only insert error we retry, because it means
// the generated code happened to collide with an existing one.
const UNIQUE_VIOLATION = "23505";
// 1M codes exist; 5 collisions in a row would mean the space is (nearly) full,
// which the live-row cap prevents long before that.
const MAX_CODE_INSERT_ATTEMPTS = 5;

// Postgres row shape (snake_case columns). Timestamps come back as ISO strings.
interface LinkingCodeRow {
  code: string;
  helper_name: string;
  helper_phone: string | null;
  senior_config: SeniorConfig | null;
  created_at: string;
  expires_at: string;
  linked_at: string | null;
  senior_device_id: string | null;
}

function rowToLinkingCode(row: LinkingCodeRow): LinkingCode {
  return {
    code: row.code,
    helperName: row.helper_name,
    // `null` from the DB maps back to `undefined` so the JSON responses keep
    // omitting these keys exactly as the in-memory version did.
    helperPhone: row.helper_phone ?? undefined,
    seniorConfig: row.senior_config ?? undefined,
    createdAt: Date.parse(row.created_at),
    expiresAt: Date.parse(row.expires_at),
    linkedAt: row.linked_at ? Date.parse(row.linked_at) : undefined,
    seniorDeviceId: row.senior_device_id ?? undefined,
  };
}

// 6-digit code from a CSPRNG. Math.random() is predictable enough that an
// attacker observing a few codes could shrink the search space — these codes
// gate access to personal data, so they must be unguessable.
function generateCode(): string {
  return String(randomInt(0, 1_000_000)).padStart(6, "0");
}

function countActiveMemoryCodes(now = Date.now()): number {
  let active = 0;
  for (const data of linkingCodes.values()) {
    if (data.expiresAt >= now) active += 1;
  }
  return active;
}

function cleanupExpiredCodes(now = Date.now()): void {
  for (const [code, data] of linkingCodes.entries()) {
    if (data.expiresAt < now) {
      linkingCodes.delete(code);
    }
  }
}

async function countActivePostgresCodes(
  supabase: SupabaseClient
): Promise<number> {
  const { count, error } = await supabase
    .from(LINKING_CODES_TABLE)
    .select("code", { count: "exact", head: true })
    .gte("expires_at", new Date().toISOString());
  if (error) throw new Error(`Supabase count error: ${error.message}`);
  return count ?? 0;
}

async function deleteExpiredPostgresCodes(
  supabase: SupabaseClient
): Promise<void> {
  const { error } = await supabase.rpc("delete_expired_linking_codes");
  if (!error) return;

  // The RPC is defined by migration 20261203_linking_codes.sql. Falling back
  // to a plain delete keeps an un-migrated deployment working instead of
  // failing every request; neither path logs row contents.
  console.warn(
    "[Linking] delete_expired_linking_codes() unavailable — falling back to a table delete"
  );
  const { error: deleteError } = await supabase
    .from(LINKING_CODES_TABLE)
    .delete()
    .lt("expires_at", new Date().toISOString());
  if (deleteError) {
    throw new Error(`Supabase delete error: ${deleteError.message}`);
  }
}

export interface CreatedLinkingCode {
  code: string;
  expiresAt: number;
  /** Live codes after this insert — log-only, never a security decision. */
  activeCodes: number;
}

/**
 * Create a linking code, enforcing the live-code cap.
 * Returns null when the cap is already reached (route answers 503).
 */
export async function createLinkingCode(
  input: GenerateInput
): Promise<CreatedLinkingCode | null> {
  // Computed once and persisted as an absolute timestamp: the expiry is 24h
  // from creation in both stores.
  const expiresAt = Date.now() + LINKING_CODE_TTL_MS;
  const supabase = getSupabase();

  if (supabase) {
    let activeCodes = await countActivePostgresCodes(supabase);
    if (activeCodes >= MAX_ACTIVE_CODES) {
      await deleteExpiredPostgresCodes(supabase);
      activeCodes = await countActivePostgresCodes(supabase);
      if (activeCodes >= MAX_ACTIVE_CODES) return null;
    }

    for (let attempt = 0; attempt < MAX_CODE_INSERT_ATTEMPTS; attempt += 1) {
      const code = generateCode();
      const { error } = await supabase.from(LINKING_CODES_TABLE).insert({
        code,
        helper_name: input.helperName,
        helper_phone: input.helperPhone ?? null,
        senior_config: input.seniorConfig ?? null,
        expires_at: new Date(expiresAt).toISOString(),
      });

      if (!error) return { code, expiresAt, activeCodes: activeCodes + 1 };
      if (error.code !== UNIQUE_VIOLATION) {
        throw new Error(`Supabase insert error: ${error.message}`);
      }
      // Code collision: draw another one and retry.
    }

    throw new Error("Could not allocate a unique linking code");
  }

  if (countActiveMemoryCodes() >= MAX_ACTIVE_CODES) {
    cleanupExpiredCodes();
    if (countActiveMemoryCodes() >= MAX_ACTIVE_CODES) return null;
  }

  let code = generateCode();
  while (linkingCodes.has(code)) {
    code = generateCode();
  }

  linkingCodes.set(code, {
    code,
    helperName: input.helperName,
    helperPhone: input.helperPhone,
    seniorConfig: input.seniorConfig,
    createdAt: Date.now(),
    expiresAt,
  });

  return { code, expiresAt, activeCodes: countActiveMemoryCodes() };
}

/** Fetch one code from whichever store is active (null when unknown). */
export async function getLinkingCode(
  code: string
): Promise<LinkingCode | null> {
  const supabase = getSupabase();
  if (!supabase) return linkingCodes.get(code) ?? null;

  const { data, error } = await supabase
    .from(LINKING_CODES_TABLE)
    .select("*")
    .eq("code", code)
    .maybeSingle();
  if (error) throw new Error(`Supabase select error: ${error.message}`);
  return data ? rowToLinkingCode(data as LinkingCodeRow) : null;
}

export async function updateLinkingCodeConfig(
  code: string,
  seniorConfig: SeniorConfig
): Promise<void> {
  const supabase = getSupabase();
  if (!supabase) {
    const existing = linkingCodes.get(code);
    if (existing) existing.seniorConfig = seniorConfig;
    return;
  }

  const { error } = await supabase
    .from(LINKING_CODES_TABLE)
    .update({ senior_config: seniorConfig })
    .eq("code", code);
  if (error) throw new Error(`Supabase update error: ${error.message}`);
}

export async function markLinkingCodeLinked(
  code: string,
  seniorDeviceId?: string
): Promise<void> {
  const linkedAt = Date.now();
  const supabase = getSupabase();
  if (!supabase) {
    const existing = linkingCodes.get(code);
    if (!existing) return;
    existing.linkedAt = linkedAt;
    existing.seniorDeviceId = seniorDeviceId;
    return;
  }

  const { error } = await supabase
    .from(LINKING_CODES_TABLE)
    .update({
      linked_at: new Date(linkedAt).toISOString(),
      // `null` when the client sent no device id, matching the previous
      // in-memory behaviour (the field was overwritten with undefined).
      senior_device_id: seniorDeviceId ?? null,
    })
    .eq("code", code);
  if (error) throw new Error(`Supabase update error: ${error.message}`);
}

export async function deleteLinkingCode(code: string): Promise<void> {
  const supabase = getSupabase();
  if (!supabase) {
    linkingCodes.delete(code);
    return;
  }

  const { error } = await supabase
    .from(LINKING_CODES_TABLE)
    .delete()
    .eq("code", code);
  if (error) throw new Error(`Supabase delete error: ${error.message}`);
}

/** Number of live (non-expired) codes — the value MAX_ACTIVE_CODES caps. */
export async function countActiveLinkingCodes(): Promise<number> {
  const supabase = getSupabase();
  return supabase ? countActivePostgresCodes(supabase) : countActiveMemoryCodes();
}

/** Prune expired codes now (the timer below does this for the Map fallback). */
export async function cleanupExpiredLinkingCodes(): Promise<void> {
  const supabase = getSupabase();
  if (supabase) {
    await deleteExpiredPostgresCodes(supabase);
    return;
  }
  cleanupExpiredCodes();
}

// Postgres prunes through delete_expired_linking_codes(), and /generate counts
// live rows anyway, so the timer is only needed for the in-memory fallback.
const cleanupTimer = setInterval(() => {
  if (isSupabaseConfigured()) return;
  cleanupExpiredCodes();
}, 5 * 60 * 1000);
cleanupTimer.unref?.();

// ─── Test hooks ─────────────────────────────────────────────────────────────
// Exported so backend/test can exercise the in-memory fallback (including the
// MAX_ACTIVE_CODES guard and the 410 paths) without a database. These are not
// reachable over HTTP and do nothing in Postgres mode.

export function resetLinkingCodesForTests(): void {
  linkingCodes.clear();
}

export function seedLinkingCodeForTests(
  code: string,
  overrides: Partial<Omit<LinkingCode, "code">> = {}
): void {
  const now = Date.now();
  linkingCodes.set(code, {
    code,
    helperName: "Test Helper",
    createdAt: now,
    expiresAt: now + LINKING_CODE_TTL_MS,
    ...overrides,
  });
}

// ─── Routes ─────────────────────────────────────────────────────────────────

/**
 * POST /api/linking/generate
 * Generate a new linking code for the helper
 */
linkingRouter.post("/generate", async (c) => {
  try {
    const input = parseBody(generateSchema, await c.req.json());
    if (!input) {
      return c.json({ error: "Invalid payload" }, 400);
    }

    const created = await createLinkingCode(input);
    if (!created) {
      return c.json({ error: "Service saturé. Réessayez plus tard." }, 503);
    }

    // Do not log the code itself (it is a bearer credential for PII).
    console.log(`[Linking] Generated code (active: ${created.activeCodes})`);

    return c.json({
      success: true,
      code: created.code,
      expiresAt: created.expiresAt,
      expiresIn: "24 heures",
    });
  } catch (error) {
    console.error("[Linking] Error generating code:", error);
    return c.json({ error: "Failed to generate code" }, 500);
  }
});

/**
 * POST /api/linking/update-config
 * Update the senior configuration for a linking code
 */
linkingRouter.post("/update-config", async (c) => {
  try {
    const input = parseBody(updateConfigSchema, await c.req.json());
    if (!input) {
      return c.json({ error: "Invalid payload" }, 400);
    }

    const linkingData = await getLinkingCode(input.code);

    if (!linkingData) {
      return c.json({ error: "Code invalide ou expiré" }, 404);
    }

    if (linkingData.expiresAt < Date.now()) {
      await deleteLinkingCode(input.code);
      return c.json({ error: "Code expiré" }, 410);
    }

    await updateLinkingCodeConfig(input.code, input.seniorConfig);

    return c.json({
      success: true,
      message: "Configuration mise à jour",
    });
  } catch (error) {
    console.error("[Linking] Error updating config:", error);
    return c.json({ error: "Failed to update config" }, 500);
  }
});

/**
 * POST /api/linking/validate
 * Validate a linking code and get the configuration (for senior)
 */
linkingRouter.post("/validate", async (c) => {
  try {
    const input = parseBody(validateSchema, await c.req.json());
    if (!input) {
      return c.json({ error: "Invalid payload" }, 400);
    }

    const linkingData = await getLinkingCode(input.code);

    if (!linkingData) {
      return c.json({ error: "Code invalide" }, 404);
    }

    if (linkingData.expiresAt < Date.now()) {
      await deleteLinkingCode(input.code);
      return c.json({ error: "Code expiré" }, 410);
    }

    // Mark as linked
    await markLinkingCodeLinked(input.code, input.seniorDeviceId);

    return c.json({
      success: true,
      helperName: linkingData.helperName,
      helperPhone: linkingData.helperPhone,
      seniorConfig: linkingData.seniorConfig,
    });
  } catch (error) {
    console.error("[Linking] Error validating code:", error);
    return c.json({ error: "Failed to validate code" }, 500);
  }
});

/**
 * GET /api/linking/status/:code
 * Check the status of a linking code (for helper to see if senior has linked)
 */
linkingRouter.get("/status/:code", async (c) => {
  try {
    const code = codeSchema.safeParse(c.req.param("code"));
    if (!code.success) {
      return c.json({ error: "Code invalide" }, 400);
    }

    const linkingData = await getLinkingCode(code.data);

    if (!linkingData) {
      return c.json({ error: "Code invalide" }, 404);
    }

    if (linkingData.expiresAt < Date.now()) {
      await deleteLinkingCode(code.data);
      return c.json({ error: "Code expiré" }, 410);
    }

    return c.json({
      success: true,
      code: code.data,
      helperName: linkingData.helperName,
      isLinked: !!linkingData.linkedAt,
      linkedAt: linkingData.linkedAt,
      expiresAt: linkingData.expiresAt,
      seniorConfig: linkingData.seniorConfig,
    });
  } catch (error) {
    console.error("[Linking] Error checking status:", error);
    return c.json({ error: "Failed to check status" }, 500);
  }
});

export { linkingRouter };
