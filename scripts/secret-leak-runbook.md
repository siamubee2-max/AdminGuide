# Secret leak — closure runbook

The repo's git history leaked 9 API keys (in `.env`/`eas.json` blobs) + a GitHub
PAT (in commit `70f1daf`'s message). This runbook closes it. Order matters.

> A verified-clean mirror was produced at `/tmp/AdminGuide-clean.git` (all branches,
> 0 secrets). `/tmp` is ephemeral — if it's gone, regenerate it in **Step 2**.

---

## Step 1 — REVOKE (do this first; the only real fix)
Rewriting history does **not** secure an already-pushed key — GitHub serves cached
commits until revocation. Revoke + reissue, store new values server-side only:

- **GitHub PAT** → https://github.com/settings/tokens (your `gh` CLI uses a separate `gho_` token — safe)
- **Anthropic** https://console.anthropic.com · **OpenAI** https://platform.openai.com/api-keys
- **xAI/Grok** https://console.x.ai · **Google** https://console.cloud.google.com → Credentials
- **ElevenLabs** https://elevenlabs.io · **RevenueCat** https://app.revenuecat.com (Apple/Google/Test)
- Also rotate if ever committed: `ADMIN_API_KEY`, `APP_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY`.

## Step 2 — Produce the clean mirror (skip if `/tmp/AdminGuide-clean.git` still exists)
```bash
cd /tmp && rm -rf AdminGuide-clean.git
git clone --mirror "file:///Volumes/EVO/AdminGuide" AdminGuide-clean.git
cd AdminGuide-clean.git
# uses the path + redaction lists from scripts/scrub-leaked-secrets.sh
git filter-repo --invert-paths \
  --path .env --path eas.json \
  --path backend/.env --path backend/.env.production \
  --path mobile/.env --path mobile/.env.production --path mobile/.env.example --path mobile/eas.json \
  --replace-text /tmp/blobs.txt --replace-message /tmp/blobs.txt --force
```
(`/tmp/blobs.txt` = the regex redaction list in `scripts/scrub-leaked-secrets.sh`.)
Verify: `git rev-list --all --objects | grep -iE '(^|/)\.env$|eas\.json$'` → empty.

## Step 3 — Force-push the clean history to GitHub (irreversible; after Step 1)
```bash
cd /tmp/AdminGuide-clean.git
git remote add origin https://github.com/siamubee2-max/AdminGuide.git
git push --mirror --force origin      # rewrites ALL branches/tags on the remote
```
Anyone else with a clone must re-clone — old SHAs are gone.

## Step 4 — Refresh your working copy
Its history is now the old (polluted) one. Carry over any uncommitted edits, then:
```bash
git clone https://github.com/siamubee2-max/AdminGuide.git AdminGuide-fresh
# re-apply your stashed/uncommitted changes into AdminGuide-fresh
```

## Step 5 — Prevent recurrence
- Confirm `.gitignore` blocks `.env*` (it does) and `eas.json`; never commit real secrets.
- Add a pre-commit secret scanner (e.g. `gitleaks`) so this can't happen again.
- Tooling: `scripts/scrub-leaked-secrets.sh` (works on the working repo) is the
  alternative to the mirror approach above.
