import { Hono } from "hono";
import { cors } from "hono/cors";
import { secureHeaders } from "hono/secure-headers";
import "./env";
import { linkingRouter } from "./routes/linking";
import { b2bRouter } from "./routes/b2b";
import { newsletterRouter } from "./routes/newsletter";
import { logger } from "hono/logger";
import { adminAuth, appKeyAuth, rateLimit } from "./middleware/auth";

const app = new Hono();

// Security headers (HSTS, X-Content-Type-Options, X-Frame-Options, etc.).
// Applied first so every response — including errors — carries them.
app.use("*", secureHeaders());

// CORS middleware - validates origin against allowlist.
// Native iOS app calls are not subject to CORS (no Origin header); these
// entries cover local dev and any future web origin (marketing site, B2B form).
// Add production web origins here as needed.
const allowed = [
  /^http:\/\/localhost(:\d+)?$/,
  /^http:\/\/127\.0\.0\.1(:\d+)?$/,
];

app.use(
  "*",
  cors({
    origin: (origin) => (origin && allowed.some((re) => re.test(origin)) ? origin : null),
    credentials: true,
  })
);

// Logging
app.use("*", logger());

// Health check endpoint
app.get("/health", (c) => c.json({ status: "ok" }));

// Rate limiting on public endpoints
app.use("/api/b2b/contact", rateLimit({ windowMs: 60 * 60 * 1000, maxRequests: 5, keyPrefix: "b2b" }));
app.use("/api/newsletter/subscribe", rateLimit({ windowMs: 60 * 60 * 1000, maxRequests: 10, keyPrefix: "nl" }));

// Linking codes gate access to personal data (helper name/phone, senior
// profile) behind a 6-digit code, so the whole namespace requires the app
// key AND tight rate limits — /validate and /status are the brute-force
// surface (1M combinations must stay far out of reach at 10 req/min).
app.use("/api/linking/*", appKeyAuth);
app.use("/api/linking/generate", rateLimit({ windowMs: 60 * 60 * 1000, maxRequests: 10, keyPrefix: "lg" }));
app.use("/api/linking/validate", rateLimit({ windowMs: 60 * 1000, maxRequests: 10, keyPrefix: "lv" }));
app.use("/api/linking/*", rateLimit({ windowMs: 60 * 1000, maxRequests: 30, keyPrefix: "lk" }));

// Admin authentication on sensitive endpoints
app.use("/api/b2b/leads", adminAuth);
app.use("/api/b2b/leads/*", adminAuth);
app.use("/api/newsletter/subscribers", adminAuth);
app.use("/api/newsletter/stats", adminAuth);

// Routes. The AI proxy lives in the Supabase Edge Function
// (supabase/functions/ai) — the former /api/ai routes were removed here so a
// single, hardened implementation (App Attest, TTS caps, market-aware
// prompts) serves all AI traffic. Point AI_API_BASE_URL at it.
app.route("/api/linking", linkingRouter);
app.route("/api/b2b", b2bRouter);
app.route("/api/newsletter", newsletterRouter);

const port = Number(process.env.PORT) || 3000;

export default {
  port,
  fetch: app.fetch,
};
