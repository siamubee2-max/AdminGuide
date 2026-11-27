// ─────────────────────────────────────────────────────────────────────────────
// Rate limiting de la fonction Edge `ai` (audit sécuritée 27/11/2026, finding H1)
// ─────────────────────────────────────────────────────────────────────────────
//
// Contexte : l'endpoint est déployé avec `--no-verify-jwt` et s'authentifie par
// une clé `X-App-Key` embarquée dans l'app (donc extractible). Sans limite de
// débit, cette clé unique donne des appels Anthropic/OpenAI illimités aux frais
// du compte. Le quota métier (`consume_scan`) ne couvre que `analyze` et n'est
// actif que si `ENFORCE_SCAN_QUOTA=true` ; ces limites-ci s'appliquent à TOUTES
// les opérations, avant toute lecture de corps.
//
// Portée : compteur en mémoire, par isolate. Ce n'est PAS une protection
// distribuée (plusieurs isolates = plusieurs compteurs) : c'est un garde-fou
// immédiat, à doubler d'un rate limit au niveau WAF/gateway ou Upstash/Redis
// pour être réellement global. Les valeurs sont réglables par secrets :
//   RATE_LIMIT_IP_PER_MIN    (défaut 30)
//   RATE_LIMIT_USER_PER_MIN  (défaut 10)
//
// Fail closed : au-delà de la limite on répond 429, on ne laisse pas passer.

export interface RateLimitOptions {
  windowMs: number;
  max: number;
}

export interface RateLimitVerdict {
  allowed: boolean;
  remaining: number;
  retryAfterSeconds: number;
}

interface Bucket {
  count: number;
  resetAt: number;
}

export class RateLimiter {
  private readonly buckets = new Map<string, Bucket>();
  private readonly options: RateLimitOptions;

  constructor(options: RateLimitOptions) {
    this.options = options;
  }

  /** Enregistre une requête pour `key` et dit si elle passe. */
  hit(key: string, now: number = Date.now()): RateLimitVerdict {
    const { windowMs, max } = this.options;
    let bucket = this.buckets.get(key);

    if (!bucket || bucket.resetAt <= now) {
      bucket = { count: 0, resetAt: now + windowMs };
      this.buckets.set(key, bucket);
    }

    bucket.count += 1;
    const allowed = bucket.count <= max;
    return {
      allowed,
      remaining: Math.max(0, max - bucket.count),
      retryAfterSeconds: Math.max(1, Math.ceil((bucket.resetAt - now) / 1000)),
    };
  }

  /** Purge les fenêtres échues — appelé par `prune` du handler. */
  prune(now: number = Date.now()): void {
    for (const [key, bucket] of this.buckets) {
      if (bucket.resetAt <= now) this.buckets.delete(key);
    }
  }

  get size(): number {
    return this.buckets.size;
  }
}

/**
 * Clé d'identification réseau. `X-Forwarded-For` est fourni par l'infrastructure
 * Supabase ; on prend la première entrée, sans en faire une preuve d'identité
 * (un client peut la forger sur un déploiement mal configuré). Le rate limit
 * par utilisateur, ci-dessous, sert de second filet.
 */
export function clientKey(req: Request): string {
  const forwarded = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim();
  if (forwarded) return `ip:${forwarded}`;
  const realIp = req.headers.get("x-real-ip")?.trim();
  if (realIp) return `ip:${realIp}`;
  return "ip:unknown";
}

/**
 * Extrait le `sub` d'un JWT Supabase SANS le vérifier (le gateway est en
 * `--no-verify-jwt` et la vérification cryptographique n'est pas le sujet ici).
 * Un attaquant peut inventer des `sub` : c'est pourquoi la limite IP reste la
 * limite primaire et celle-ci un simple ralentisseur par identité.
 */
export function userKeyFromAuth(authHeader: string | null): string | null {
  if (!authHeader?.startsWith("Bearer ")) return null;
  const jw = authHeader.slice(7).trim();
  if (!jw || jw.split(".").length !== 3) return null;
  try {
    const payload = jw.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = payload + "=".repeat((4 - (payload.length % 4)) % 4);
    const decoded = JSON.parse(atob(padded)) as { sub?: unknown };
    return typeof decoded.sub === "string" && decoded.sub.length > 0 ? `user:${decoded.sub}` : null;
  } catch {
    return null;
  }
}

/** Limites lues dans l'environnement, avec défauts prudents. */
export function limitsFromEnv(env: (name: string) => string | undefined): {
  ipPerMinute: number;
  userPerMinute: number;
} {
  const parse = (name: string, fallback: number): number => {
    const raw = env(name);
    if (!raw) return fallback;
    const value = Number.parseInt(raw, 10);
    return Number.isFinite(value) && value > 0 ? value : fallback;
  };
  return {
    ipPerMinute: parse("RATE_LIMIT_IP_PER_MIN", 30),
    userPerMinute: parse("RATE_LIMIT_USER_PER_MIN", 10),
  };
}
