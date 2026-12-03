# 🔴 Credential Revocation Checklist

**Why this exists:** Credentials were committed to git history (`mobile/.env`,
`mobile/.env.production`, `mobile/eas.json`, and the message of commit `70f1daf`). They remain
readable in history regardless of working-tree cleanup. **Revocation at the provider is the only
fix** — history rewriting (BFG / `git filter-repo`) is cleanup, not remediation, and must not be
treated as a substitute for the steps below.

Credentials are identified by their **environment-variable name only** — no secret values or
prefixes are reproduced here, by design. Locate each in its dashboard, revoke the old one, issue a
new one, and store the new value server-side only.

> **Scope correction (adversarial review):** The original report listed 6 keys. The historical
> `mobile/.env` actually contained **9** (env-var names below). Two — xAI/Grok and RevenueCat
> Google — were missing from the first revocation pass.

---

## État vérifié le 03/12/2026 (scan automatisé de l'historique)

`python3 scripts/scan-secrets.py` parcourt **tous les blobs atteignables** et **tous les messages
de commit** (dépôt public). Résultat :

| Emplacement | Constat | Action |
|---|---|---|
| Blobs (`mobile/.env`, `mobile/eas.json`, …) | **0 détection** (Anthropic, OpenAI, xAI, Google, ElevenLabs, RevenueCat, PAT, JWT) | Rien à faire : ces fichiers ne sont plus dans l'historique atteignable |
| Commit `70f1daf` (PAT GitHub) | **Commit absent** de l'historique (`fatal: Not a valid object name`) — réécriture déjà passée | Cocher la ligne « GitHub PAT » ci-dessous après confirmation |
| Commit `d684ccf` (message) | **Préfixe tronqué** d'une clé OpenAI : 135 caractères suivis de `…` (une clé `sk-proj-` complète en fait ~164). Branches publiques `copilot/debug-expo-submissions` et `copilot/set-up-copilot-instructions` | **Rotation recommandée sans urgence** : le préfixe seul n'authentifie pas. Si la clé a circulé entière ailleurs (chat, ticket), la révoquer. |
| Messages de commit (2 commits) | Clés **anon** Supabase d'un ancien projet (`role: anon`) | Aucune action : une clé anon est publique par conception |

Le scan tourne en CI (`job « Secrets — historique Git complet »`). Toute nouvelle détection échoue
le build. Une dette connue se déclare dans `scripts/secret-baseline.txt` — **à supprimer** dès la
clé révoquée et l'historique réécrit, sinon elle n'est plus surveillée.

---

## Step 1 — Revoke (do these first, in any order)

- [ ] **GitHub PAT** (in commit `70f1daf` message)
      → https://github.com/settings/tokens — delete. *Highest urgency: account/repo write access.*
- [ ] **Anthropic** — `EXPO_PUBLIC_VIBECODE_ANTHROPIC_API_KEY`
      → https://console.anthropic.com → API Keys → revoke.
- [ ] **OpenAI** — `EXPO_PUBLIC_VIBECODE_OPENAI_API_KEY`
      → https://platform.openai.com/api-keys → revoke.
      *Priorité réduite* : ce qui reste dans l'historique est un préfixe tronqué (voir tableau
      ci-dessus). Tourner la clé si sa valeur complète a circulé ailleurs.
- [ ] **xAI / Grok** — `EXPO_PUBLIC_VIBECODE_GROK_API_KEY`
      → https://console.x.ai → API Keys → revoke.
- [ ] **Google AI** — `EXPO_PUBLIC_VIBECODE_GOOGLE_API_KEY`
      → https://console.cloud.google.com → APIs & Services → Credentials → delete/rotate.
- [ ] **ElevenLabs** — `EXPO_PUBLIC_VIBECODE_ELEVENLABS_API_KEY`
      → https://elevenlabs.io → Profile → API Key → regenerate.
- [ ] **RevenueCat (Apple)** — `EXPO_PUBLIC_VIBECODE_REVENUECAT_APPLE_KEY`
      → https://app.revenuecat.com → Project → API Keys → rotate.
- [ ] **RevenueCat (Google)** — `EXPO_PUBLIC_VIBECODE_REVENUECAT_GOOGLE_KEY`
      → https://app.revenuecat.com → rotate.
- [ ] **RevenueCat (Test)** — `EXPO_PUBLIC_VIBECODE_REVENUECAT_TEST_KEY`
      → https://app.revenuecat.com → rotate.

## Step 2 — Re-issue & store correctly

- [ ] Put each NEW key in `backend/.env` **only** (server-side). Never in any `EXPO_PUBLIC_*` var.
- [ ] Set new values in the production host's secret manager (Cloud Run / Replit secrets).
- [ ] Confirm `backend/.env` is git-ignored (verified present in `.gitignore`).
- [ ] Also rotate the server-only secrets that gate the new architecture, if they were ever
      committed: `ADMIN_API_KEY`, `APP_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY`.

## Step 3 — Verify the leak is closed

- [ ] Provider dashboards show the old keys revoked (or usage = 0 going forward).
- [ ] Review billing for anomalous usage between leak and revocation (AI + RevenueCat especially).

## Step 4 — Cleanup (optional, AFTER revocation)

- [ ] Rewrite history with BFG / `git filter-repo` to strip the secrets, then force-push.
      Reduces casual discovery but does NOT secure already-leaked keys — Step 1 does.
- [ ] **Supprimer l'entrée correspondante de `scripts/secret-baseline.txt`** (sinon le scan CI
      cesse de surveiller cette clé) et relancer `python3 scripts/scan-secrets.py`.

---

### Cross-reference / corrections to RAPPORT_SECURITE_REFACTORING.md
- Header cites commit `4d79748`, which does not exist in this repo. The actual audit commit is
  `78bba58` ("feat: security audit fixes + architecture refactoring").
- Report originally listed 6 leaked keys; the real count is **9** (this file is authoritative).
- Report §2.2 stated AI rate limit = 20 req/min; the deployed value is **5 req/min** (`index.ts:41`).
- `ai_cache` table and `JWT_SECRET` are documented but **not implemented** in code.
