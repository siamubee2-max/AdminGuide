import type { Context, Next } from "hono";
import { getConnInfo } from "hono/bun";
import { timingSafeEqual } from "node:crypto";

// X-Forwarded-For is client-supplied and spoofable unless a trusted proxy
// overwrites it. Only honor it when explicitly running behind one.
const TRUST_PROXY = process.env.TRUST_PROXY === "true";

/**
 * Resolve the client IP for rate-limit keying.
 *
 * Behind a trusted proxy (Cloud Run/Render/etc. set TRUST_PROXY=true), the
 * platform supplies a reliable X-Forwarded-For. Otherwise we use the real
 * socket address, which a client cannot forge — preventing both rate-limit
 * bypass (spoofed XFF) and a shared "unknown" bucket that one caller could
 * exhaust for everyone.
 */
function clientIp(c: Context): string {
  if (TRUST_PROXY) {
    const xff = c.req.header("x-forwarded-for")?.split(",")[0]?.trim();
    if (xff) return xff;
  }
  try {
    return getConnInfo(c).remote.address ?? "unknown";
  } catch {
    return "unknown";
  }
}

/**
 * Constant-time string comparison.
 *
 * Returns false on length mismatch (length is not secret here) and otherwise
 * compares in constant time to avoid leaking the secret via response timing.
 */
function safeEqual(a: string, b: string): boolean {
  const ab = Buffer.from(a);
  const bb = Buffer.from(b);
  if (ab.length !== bb.length) return false;
  return timingSafeEqual(ab, bb);
}

/**
 * Admin API Key Authentication Middleware
 *
 * Protects admin endpoints (leads, subscribers list, stats) by requiring
 * a valid API key in the Authorization header.
 *
 * Usage: adminAuth middleware on admin-only routes
 * Header: Authorization: Bearer <ADMIN_API_KEY>
 */

const ADMIN_API_KEY = process.env.ADMIN_API_KEY;

/**
 * App API Key Authentication Middleware
 *
 * Protects AI endpoints from unauthorized access by requiring
 * a valid app key in the X-App-Key header. This prevents external
 * abuse of expensive AI API calls.
 */

const APP_API_KEY = process.env.APP_API_KEY;

export async function appKeyAuth(c: Context, next: Next) {
  if (!APP_API_KEY) {
    // Fail closed in production: an unconfigured key must not silently open
    // the (billable) AI endpoints to the world. Only development is permissive.
    if (process.env.NODE_ENV === "production") {
      console.error(
        "[Auth] APP_API_KEY not configured — AI endpoints disabled in production"
      );
      return c.json(
        { error: "AI access is not configured. Set APP_API_KEY in environment." },
        503
      );
    }
    console.warn(
      "[Auth] APP_API_KEY not set — allowing AI requests (development only)"
    );
    await next();
    return;
  }

  const appKey = c.req.header("X-App-Key");

  if (!appKey || !safeEqual(appKey, APP_API_KEY)) {
    return c.json({ error: "Unauthorized" }, 401);
  }

  await next();
}

export async function adminAuth(c: Context, next: Next) {
  // If no ADMIN_API_KEY is configured, block all admin access in production
  if (!ADMIN_API_KEY) {
    console.warn(
      "[Auth] ADMIN_API_KEY not configured — admin endpoints are disabled"
    );
    return c.json(
      {
        error: "Admin access is not configured. Set ADMIN_API_KEY in environment.",
      },
      503
    );
  }

  const authHeader = c.req.header("Authorization");

  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return c.json(
      { error: "Missing or invalid Authorization header. Use: Bearer <api_key>" },
      401
    );
  }

  const token = authHeader.replace("Bearer ", "").trim();

  if (!safeEqual(token, ADMIN_API_KEY)) {
    console.warn("[Auth] Invalid admin API key attempt");
    return c.json({ error: "Invalid API key" }, 403);
  }

  await next();
}

/**
 * Rate Limiting Middleware
 *
 * Simple in-memory rate limiter to prevent abuse on public endpoints.
 * In production, use Redis for distributed rate limiting.
 */

interface RateLimitEntry {
  count: number;
  resetAt: number;
}

const rateLimitStore = new Map<string, RateLimitEntry>();

// Clean up expired entries every 5 minutes
setInterval(() => {
  const now = Date.now();
  for (const [key, entry] of rateLimitStore) {
    if (entry.resetAt <= now) {
      rateLimitStore.delete(key);
    }
  }
}, 5 * 60 * 1000);

export function rateLimit(options: {
  windowMs: number;
  maxRequests: number;
  keyPrefix?: string;
}) {
  const { windowMs, maxRequests, keyPrefix = "rl" } = options;

  return async (c: Context, next: Next) => {
    const ip = clientIp(c);
    const key = `${keyPrefix}:${ip}`;
    const now = Date.now();

    let entry = rateLimitStore.get(key);

    if (!entry || entry.resetAt <= now) {
      entry = { count: 0, resetAt: now + windowMs };
      rateLimitStore.set(key, entry);
    }

    entry.count++;

    if (entry.count > maxRequests) {
      const retryAfter = Math.ceil((entry.resetAt - now) / 1000);
      c.header("Retry-After", String(retryAfter));
      return c.json(
        {
          error: "Trop de requêtes. Veuillez réessayer plus tard.",
          retryAfter,
        },
        429
      );
    }

    c.header("X-RateLimit-Limit", String(maxRequests));
    c.header("X-RateLimit-Remaining", String(maxRequests - entry.count));
    c.header("X-RateLimit-Reset", String(Math.ceil(entry.resetAt / 1000)));

    await next();
  };
}
