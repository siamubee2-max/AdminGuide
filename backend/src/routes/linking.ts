import { Hono } from "hono";
import { randomInt } from "node:crypto";
import { z } from "zod";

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

// ─── Store ──────────────────────────────────────────────────────────────────

// In-memory store for linking codes (in production, use a database)
interface LinkingCode {
  code: string;
  helperName: string;
  helperPhone?: string;
  seniorConfig?: z.infer<typeof seniorConfigSchema>;
  createdAt: number;
  expiresAt: number;
  linkedAt?: number;
  seniorDeviceId?: string;
}

const linkingCodes = new Map<string, LinkingCode>();

// Hard cap on live codes so an abusive caller can't grow the map without
// bound (memory DoS). Reached only under attack — normal traffic expires
// codes after 24h and cleanup runs every 5 minutes.
const MAX_ACTIVE_CODES = 10_000;

// 6-digit code from a CSPRNG. Math.random() is predictable enough that an
// attacker observing a few codes could shrink the search space — these codes
// gate access to personal data, so they must be unguessable.
function generateCode(): string {
  return String(randomInt(0, 1_000_000)).padStart(6, "0");
}

// Clean up expired codes periodically
function cleanupExpiredCodes() {
  const now = Date.now();
  for (const [code, data] of linkingCodes.entries()) {
    if (data.expiresAt < now) {
      linkingCodes.delete(code);
    }
  }
}

// Run cleanup every 5 minutes
setInterval(cleanupExpiredCodes, 5 * 60 * 1000);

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

    if (linkingCodes.size >= MAX_ACTIVE_CODES) {
      cleanupExpiredCodes();
      if (linkingCodes.size >= MAX_ACTIVE_CODES) {
        return c.json({ error: "Service saturé. Réessayez plus tard." }, 503);
      }
    }

    // Generate unique code
    let code: string;
    do {
      code = generateCode();
    } while (linkingCodes.has(code));

    const now = Date.now();
    const expiresAt = now + 24 * 60 * 60 * 1000; // 24 hours

    linkingCodes.set(code, {
      code,
      helperName: input.helperName,
      helperPhone: input.helperPhone,
      seniorConfig: input.seniorConfig,
      createdAt: now,
      expiresAt,
    });

    // Do not log the code itself (it is a bearer credential for PII).
    console.log(`[Linking] Generated code (active: ${linkingCodes.size})`);

    return c.json({
      success: true,
      code,
      expiresAt,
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

    const linkingData = linkingCodes.get(input.code);

    if (!linkingData) {
      return c.json({ error: "Code invalide ou expiré" }, 404);
    }

    if (linkingData.expiresAt < Date.now()) {
      linkingCodes.delete(input.code);
      return c.json({ error: "Code expiré" }, 410);
    }

    linkingData.seniorConfig = input.seniorConfig;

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

    const linkingData = linkingCodes.get(input.code);

    if (!linkingData) {
      return c.json({ error: "Code invalide" }, 404);
    }

    if (linkingData.expiresAt < Date.now()) {
      linkingCodes.delete(input.code);
      return c.json({ error: "Code expiré" }, 410);
    }

    // Mark as linked
    linkingData.linkedAt = Date.now();
    linkingData.seniorDeviceId = input.seniorDeviceId;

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

    const linkingData = linkingCodes.get(code.data);

    if (!linkingData) {
      return c.json({ error: "Code invalide" }, 404);
    }

    if (linkingData.expiresAt < Date.now()) {
      linkingCodes.delete(code.data);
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
