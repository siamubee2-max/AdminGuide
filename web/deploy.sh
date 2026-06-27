#!/usr/bin/env bash
# AdminGuide — Deploy web/ to Hostinger via FTP
#
# Usage:
#   ./deploy.sh              Safe sync: upload/update files only (never deletes).
#   ./deploy.sh --dry-run    Show what WOULD change, transfer nothing.
#   ./deploy.sh --delete     Mirror with remote deletions (DESTRUCTIVE, confirmed).
#
# IMPORTANT: inferencevision.store is a SHARED host serving several apps. A
# mirror with --delete removes any remote file not present in this web/ folder.
# If REMOTE_DIR is the site root, that wipes the OTHER apps' pages. This script
# refuses --delete against the root and asks for confirmation.
#
# Prerequisites: brew install lftp

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env.deploy"

DRY_RUN=0
DELETE=0
case "${1:-}" in
  --dry-run) DRY_RUN=1 ;;
  --delete)  DELETE=1 ;;
  "")        ;;
  *) echo "ERROR: unknown argument '$1' (use --dry-run or --delete)"; exit 1 ;;
esac

if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: $ENV_FILE not found. Create it from .env.deploy.example"
  exit 1
fi

# shellcheck source=.env.deploy
source "$ENV_FILE"

if [[ -z "${FTP_USER:-}" || -z "${FTP_PASS:-}" || -z "${FTP_HOST:-}" ]]; then
  echo "ERROR: FTP_HOST, FTP_USER and FTP_PASS must be set in $ENV_FILE"
  exit 1
fi

REMOTE_DIR="${REMOTE_DIR:-}"
if [[ -z "$REMOTE_DIR" ]]; then
  echo "ERROR: REMOTE_DIR must be set in $ENV_FILE (e.g. /adminguide)."
  exit 1
fi

# Guard: never allow destructive deletion against the shared site root.
normalized="${REMOTE_DIR%/}"   # strip a single trailing slash
if [[ $DELETE -eq 1 && ( -z "$normalized" || "$normalized" == "/public_html" || "$normalized" == "/htdocs" || "$normalized" == "/www" ) ]]; then
  echo "ERROR: refusing --delete against the site root ('$REMOTE_DIR')."
  echo "       That would remove other apps' files on this shared host."
  echo "       Point REMOTE_DIR at an AdminGuide-specific subdirectory first."
  exit 1
fi

# Build the mirror options.
MIRROR_OPTS=(--reverse --verbose
  --exclude='.DS_Store'
  --exclude='.env.deploy'
  --exclude='deploy.sh')
[[ $DRY_RUN -eq 1 ]] && MIRROR_OPTS+=(--dry-run)
[[ $DELETE  -eq 1 ]] && MIRROR_OPTS+=(--delete)

if [[ $DELETE -eq 1 ]]; then
  echo "⚠️   DESTRUCTIVE deploy: files on $FTP_HOST:$REMOTE_DIR not present in"
  echo "    $SCRIPT_DIR/ will be DELETED."
  read -r -p "    Type 'yes' to continue: " confirm
  [[ "$confirm" == "yes" ]] || { echo "Aborted."; exit 1; }
fi

if [[ $DRY_RUN -eq 1 ]]; then
  echo "🔎  Dry run — previewing changes to inferencevision.store …"
else
  echo "📦  Deploying AdminGuide web → inferencevision.store …"
fi

# lftp embeds user:pass in the URLs it logs; mask them in our output. pipefail
# (set at the top) keeps an lftp failure from being hidden by the sed exit code.
{
lftp -u "$FTP_USER","$FTP_PASS" "$FTP_HOST" <<EOF
set ftp:ssl-allow yes
set ssl:verify-certificate yes
# Hostinger exposes only an IP for FTP, with a wildcard *.hstgr.io certificate,
# so the hostname can never match. Keep CA-chain validation (rejects self-signed
# / invalid certs) but skip the hostname check, which is impossible by IP here.
set ssl:check-hostname no
set net:timeout 30
set cmd:fail-exit yes
mirror ${MIRROR_OPTS[*]} "$SCRIPT_DIR/" "$REMOTE_DIR/"
bye
EOF
} 2>&1 | sed -E 's#(ftps?)://[^@ ]*@#\1://***:***@#g'

if [[ $DRY_RUN -eq 1 ]]; then
  echo "✅  Dry run complete (nothing transferred)."
else
  echo "✅  Deploy complete → https://inferencevision.store"
fi
