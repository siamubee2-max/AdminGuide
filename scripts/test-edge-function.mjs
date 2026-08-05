#!/usr/bin/env node
/**
 * AdminGuide — Edge Function smoke-test + optional secret provisioning
 *
 * Usage (depuis la racine du dépôt, après `npm install && npx playwright install chromium`) :
 *
 *   # Tester seulement (secrets déjà configurés) :
 *   APP_API_KEY=ma_valeur node scripts/test-edge-function.mjs
 *
 *   # Configurer les secrets ET tester en une commande :
 *   SUPABASE_ACCESS_TOKEN=sbp_... \
 *   APP_API_KEY=ma_valeur \
 *   ANTHROPIC_API_KEY=sk-ant-... \
 *   OPENAI_API_KEY=sk-... \
 *   node scripts/test-edge-function.mjs
 *
 * Comportement fail-closed :
 *   Quand APP_API_KEY n'est pas configuré côté Supabase, TOUTES les requêtes
 *   retournent 503 — même avec un mauvais X-App-Key. La fonction ne peut pas
 *   vérifier la clé si elle ne la connaît pas. C'est voulu (fail-closed).
 *   Après `supabase secrets set APP_API_KEY=...`, les tests distincts 401/400
 *   deviennent observables.
 *
 * Ouvre un rapport HTML dans Chromium à la fin.
 * Quitte avec code 1 si un test échoue.
 */

import { chromium } from "playwright";
import { writeFileSync, mkdirSync } from "fs";
import { join } from "path";

const PROJECT_REF = "xoabtsjflcbmurmmaezx";
const FUNCTION_BASE = `https://${PROJECT_REF}.supabase.co/functions/v1/ai`;
const MGMT_API = "https://api.supabase.com";

const ENV = {
  token: process.env.SUPABASE_ACCESS_TOKEN,
  appKey: process.env.APP_API_KEY,
  anthropic: process.env.ANTHROPIC_API_KEY,
  openai: process.env.OPENAI_API_KEY,
};

// ─── 1. Provisionnement des secrets via Management API ───────────────────────

async function provisionSecrets() {
  if (!ENV.token) {
    console.log("ℹ️  SUPABASE_ACCESS_TOKEN absent — skip provisionnement secrets");
    return null;
  }

  const toSet = Object.entries({
    APP_API_KEY: ENV.appKey,
    ANTHROPIC_API_KEY: ENV.anthropic,
    OPENAI_API_KEY: ENV.openai,
  }).filter(([, v]) => v);

  if (toSet.length === 0) {
    console.log("ℹ️  Aucune valeur de secret fournie en env — skip provisionnement");
    return null;
  }

  console.log(`🔑  Configuration de ${toSet.length} secret(s) : ${toSet.map(([k]) => k).join(", ")}`);

  const res = await fetch(`${MGMT_API}/v1/projects/${PROJECT_REF}/secrets`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${ENV.token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(toSet.map(([name, value]) => ({ name, value }))),
  });

  if (!res.ok) {
    const body = await res.text();
    throw new Error(`Management API ${res.status}: ${body}`);
  }

  console.log("✅  Secrets configurés — attente 5s pour propagation...");
  await new Promise((r) => setTimeout(r, 5000));
  return toSet.map(([k]) => k);
}

// ─── 2. Cas de test ──────────────────────────────────────────────────────────

function buildTests() {
  return [
    {
      name: "Fail-closed (sans clé)",
      description:
        "Sans X-App-Key → 503 si APP_API_KEY absent côté serveur (fail-closed), 401 sinon",
      expectedStatus: [401, 503],
      async run(req) {
        return req.post(`${FUNCTION_BASE}/analyze`, {
          headers: { "Content-Type": "application/json" },
          data: { language: "fr" },
          failOnStatusCode: false,
        });
      },
    },
    {
      name: "Mauvaise clé",
      description:
        "X-App-Key incorrect → 401 quand APP_API_KEY est configuré, 503 sinon (fail-closed)",
      // Quand APP_API_KEY n'est pas configuré côté serveur, la fonction ne peut
      // pas comparer la clé fournie et retourne 503 pour toute requête.
      expectedStatus: [401, 503],
      async run(req) {
        return req.post(`${FUNCTION_BASE}/analyze`, {
          headers: {
            "Content-Type": "application/json",
            "X-App-Key": "wrong-key-intentional",
          },
          data: { language: "fr" },
          failOnStatusCode: false,
        });
      },
    },
    ...(ENV.appKey
      ? [
          {
            name: "Bonne clé, sans image",
            description: "X-App-Key correct mais pas d'image → 400",
            expectedStatus: [400],
            async run(req) {
              return req.post(`${FUNCTION_BASE}/analyze`, {
                headers: {
                  "Content-Type": "application/json",
                  "X-App-Key": ENV.appKey,
                },
                data: { language: "fr" },
                failOnStatusCode: false,
              });
            },
          },
          {
            name: "generate-response (bonne clé, sans contenu)",
            description: "Route generate-response → 400 sans contenu obligatoire",
            expectedStatus: [400],
            async run(req) {
              return req.post(`${FUNCTION_BASE}/generate-response`, {
                headers: {
                  "Content-Type": "application/json",
                  "X-App-Key": ENV.appKey,
                },
                data: {},
                failOnStatusCode: false,
              });
            },
          },
          {
            name: "speech-to-text (bonne clé, sans audio)",
            description: "Route speech-to-text → 400 sans audio obligatoire",
            expectedStatus: [400],
            async run(req) {
              return req.post(`${FUNCTION_BASE}/speech-to-text`, {
                headers: {
                  "Content-Type": "application/json",
                  "X-App-Key": ENV.appKey,
                },
                data: {},
                failOnStatusCode: false,
              });
            },
          },
          {
            name: "Route inconnue",
            description: "Segment de chemin inconnu → 404",
            expectedStatus: [404],
            async run(req) {
              return req.post(`${FUNCTION_BASE}/unknown-route`, {
                headers: {
                  "Content-Type": "application/json",
                  "X-App-Key": ENV.appKey,
                },
                data: {},
                failOnStatusCode: false,
              });
            },
          },
        ]
      : []),
  ];
}

// ─── 3. Rapport HTML ─────────────────────────────────────────────────────────

function buildReport(results, provisioned) {
  const pass = results.filter((r) => r.ok).length;
  const fail = results.filter((r) => !r.ok).length;
  const allGreen = fail === 0;
  const inFailClosed = results.some((r) => r.actualStatus === 503);

  const rows = results
    .map(
      (r) => `
    <tr class="${r.ok ? "pass" : "fail"}">
      <td>${r.ok ? "✅" : "❌"}</td>
      <td><strong>${r.name}</strong><br><small>${r.description}</small></td>
      <td class="mono">${r.expectedStatus.join(" | ")}</td>
      <td class="mono">${r.actualStatus}</td>
      <td class="body">${r.body ? escHtml(r.body.slice(0, 300)) : ""}</td>
    </tr>`
    )
    .join("");

  const secretNote = provisioned
    ? `<p class="note">🔑 Secrets configurés cette session : <code>${provisioned.join(", ")}</code></p>`
    : provisioned === null && ENV.token
    ? `<p class="note warn">⚠️  Provisionnement demandé mais aucune valeur fournie.</p>`
    : `<p class="note">ℹ️  Secrets non provisionnés (SUPABASE_ACCESS_TOKEN absent).</p>`;

  const failClosedNote = inFailClosed
    ? `<p class="note warn">⚠️  <strong>Mode fail-closed détecté</strong> : APP_API_KEY n'est pas encore configuré côté Supabase. Configurez-le via <code>supabase secrets set APP_API_KEY=... --project-ref ${PROJECT_REF}</code> puis relancez avec APP_API_KEY en env local pour voir tous les tests.</p>`
    : "";

  return `<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<title>AdminGuide — Edge Function Test Report</title>
<style>
  body { font-family: -apple-system, sans-serif; margin: 0; padding: 24px; background: #f5f5f7; color: #1d1d1f; }
  h1 { font-size: 22px; margin-bottom: 4px; }
  .badge { display: inline-block; padding: 4px 12px; border-radius: 20px; font-weight: 600; font-size: 14px; margin-left: 8px; }
  .green { background: #d1fae5; color: #065f46; }
  .red   { background: #fee2e2; color: #991b1b; }
  .amber { background: #fef3c7; color: #92400e; }
  .note  { font-size: 13px; color: #555; margin: 12px 0; }
  .note.warn { color: #b45309; }
  table  { width: 100%; border-collapse: collapse; background: white; border-radius: 12px; overflow: hidden; box-shadow: 0 1px 4px rgba(0,0,0,.08); margin-top: 16px; }
  th     { background: #1d1d1f; color: white; padding: 10px 14px; text-align: left; font-size: 13px; }
  td     { padding: 10px 14px; border-bottom: 1px solid #e5e7eb; font-size: 13px; vertical-align: top; }
  tr.pass td { background: #f0fdf4; }
  tr.fail td { background: #fef2f2; }
  .mono  { font-family: monospace; }
  .body  { max-width: 300px; word-break: break-all; color: #555; }
  .summary { margin-top: 20px; font-size: 14px; }
  code   { background: #e5e7eb; padding: 1px 5px; border-radius: 4px; font-size: 12px; }
  small  { color: #6b7280; }
</style>
</head>
<body>
<h1>AdminGuide — Rapport de test Edge Function
  <span class="badge ${allGreen ? "green" : "red"}">${allGreen ? "TOUS VERTS" : `${fail} ÉCHEC(S)`}</span>
  ${inFailClosed ? "<span class=\"badge amber\">FAIL-CLOSED</span>" : ""}
</h1>
<p style="color:#6b7280;font-size:13px">Endpoint : <code>${FUNCTION_BASE}</code> — ${new Date().toLocaleString("fr-FR")}</p>
${secretNote}
${failClosedNote}
<table>
  <thead><tr><th></th><th>Cas de test</th><th>Attendu</th><th>Obtenu</th><th>Corps</th></tr></thead>
  <tbody>${rows}</tbody>
</table>
<p class="summary">${pass} réussi(s) / ${fail} échoué(s) sur ${results.length} tests.</p>
</body></html>`;
}

function escHtml(s) {
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

// ─── Main ────────────────────────────────────────────────────────────────────

(async () => {
  let provisioned = null;
  try {
    provisioned = await provisionSecrets();
  } catch (e) {
    console.error("❌  Erreur provisionnement :", e.message);
    process.exit(1);
  }

  const browser = await chromium.launch({ headless: true });
  const context = await browser.newContext({
    ignoreHTTPSErrors: false,
  });

  const tests = buildTests();
  const results = [];

  console.log(`\n🧪  Exécution de ${tests.length} tests...\n`);

  for (const test of tests) {
    let actualStatus, body;
    try {
      const res = await test.run(context.request);
      actualStatus = res.status();
      body = await res.text();
    } catch (e) {
      actualStatus = 0;
      body = e.message;
    }

    const ok = test.expectedStatus.includes(actualStatus);
    results.push({
      name: test.name,
      description: test.description,
      expectedStatus: test.expectedStatus,
      actualStatus,
      body,
      ok,
    });

    const icon = ok ? "✅" : "❌";
    console.log(`  ${icon}  ${test.name} → HTTP ${actualStatus}`);
    if (!ok) console.log(`       Corps : ${body?.slice(0, 120)}`);
  }

  const inFailClosed = results.some((r) => r.actualStatus === 503);
  if (inFailClosed) {
    console.log(
      "\n⚠️  Mode fail-closed : APP_API_KEY absent côté Supabase."
    );
    console.log(
      "   → supabase secrets set APP_API_KEY=... --project-ref xoabtsjflcbmurmmaezx"
    );
    console.log(
      "   Puis relancez avec APP_API_KEY=... en env local pour tous les tests.\n"
    );
  }

  // Rapport HTML
  const reportDir = join(process.cwd(), "scripts", ".report");
  mkdirSync(reportDir, { recursive: true });
  const reportPath = join(reportDir, "edge-function-test.html");
  writeFileSync(reportPath, buildReport(results, provisioned));
  console.log(`📄  Rapport : ${reportPath}`);

  // Ouvrir dans Chromium visible
  const viewBrowser = await chromium.launch({ headless: false });
  const page = await viewBrowser.newPage();
  await page.goto(`file://${reportPath}`);
  await page.screenshot({ path: join(reportDir, "report.png"), fullPage: true });
  console.log("📸  Screenshot : scripts/.report/report.png");
  console.log("   (Fermez la fenêtre pour continuer)\n");
  await page.waitForEvent("close", { timeout: 120_000 }).catch(() => {});

  await viewBrowser.close();
  await context.close();
  await browser.close();

  const failed = results.filter((r) => !r.ok).length;
  if (failed > 0) {
    console.error(`\n❌  ${failed} test(s) ont échoué.`);
    process.exit(1);
  }
  console.log("\n✅  Tous les tests sont verts.");
})();
