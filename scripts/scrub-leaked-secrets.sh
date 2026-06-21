#!/usr/bin/env bash
#
# scrub-leaked-secrets.sh — remove leaked secrets from AdminGuide git history.
#
# ⚠️  READ FIRST
#  • This REWRITES ALL HISTORY (every commit SHA changes) and requires a
#    FORCE-PUSH to origin (github.com/siamubee2-max/AdminGuide). It affects all
#    branches and anyone who has cloned the repo.
#  • It does NOT secure already-leaked keys. REVOKE them at the provider
#    dashboards FIRST — GitHub keeps unreachable commits cached, so a scrub
#    alone is not enough. Revocation is the real fix; this is cleanup.
#  • Run on a FRESH clone if possible. A backup is cheap; this is not reversible.
#
# Usage:
#   ./scripts/scrub-leaked-secrets.sh           # dry-run: show targets, do nothing
#   ./scripts/scrub-leaked-secrets.sh --run      # perform the rewrite (local only)
#   # then follow the printed force-push instructions.

set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

RUN="${1:-}"

# Files that contained secrets — removed from ALL history.
PATHS=( "mobile/.env" "mobile/.env.production" "mobile/.env.example" "mobile/eas.json" )

echo "=== Targets ==="
echo "Remove from history:"; printf '  %s\n' "${PATHS[@]}"
echo "Redact in commit messages: github_pat_*, sk-ant-*, sk-proj-*, xai-* tokens"
echo

if ! command -v git-filter-repo >/dev/null 2>&1; then
  echo "ERROR: git-filter-repo not found. Install: brew install git-filter-repo"
  exit 1
fi

if [[ "$RUN" != "--run" ]]; then
  echo "DRY-RUN. Re-run with --run to rewrite history. Nothing changed."
  echo "Currently present in history:"
  git rev-list --all --objects | grep -iE 'mobile/\.env|eas\.json' | awk '{print "  "$2}' | sort -u
  exit 0
fi

# Safety: clean working tree required.
if [[ -n "$(git status --porcelain)" ]]; then
  echo "ERROR: working tree not clean. Commit/stash first."; exit 1
fi

# Message redaction expressions (regex; no secret values hardcoded here).
REPL="$(mktemp)"
cat > "$REPL" <<'EOF'
regex:github_pat_[A-Za-z0-9_]+==>github_pat_***REVOKED***
regex:sk-ant-[A-Za-z0-9_-]+==>sk-ant-***REVOKED***
regex:sk-proj-[A-Za-z0-9_-]+==>sk-proj-***REVOKED***
regex:xai-[A-Za-z0-9_-]+==>xai-***REVOKED***
EOF

PATH_ARGS=(); for p in "${PATHS[@]}"; do PATH_ARGS+=( --path "$p" ); done

echo "Rewriting history (removing paths + redacting messages)…"
git filter-repo --invert-paths "${PATH_ARGS[@]}" --replace-message "$REPL" --force
rm -f "$REPL"

cat <<'NEXT'

=== Rewrite complete (local). Next steps ===
1. Verify the secrets are gone:
     git rev-list --all --objects | grep -iE 'mobile/\.env|eas\.json'   # expect: empty
     git log --all --oneline | head                                     # SHAs changed
2. Re-add origin (filter-repo removes it as a safeguard):
     git remote add origin https://github.com/siamubee2-max/AdminGuide.git
3. Force-push ALL branches + tags (rewrites the remote — coordinate with anyone
   who has a clone; they must re-clone):
     git push origin --force --all
     git push origin --force --tags
4. REVOKE the keys at the provider dashboards if you have not already — GitHub
   may still serve the old commits from cache until then.
NEXT
