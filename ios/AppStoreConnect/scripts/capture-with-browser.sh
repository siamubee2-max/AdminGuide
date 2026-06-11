#!/usr/bin/env bash
# Génère les captures L99 via Playwright MCP ou node (serveur preview requis sur :8765)
set -euo pipefail
PREVIEW="$(cd "$(dirname "$0")/../screenshots/preview" && pwd)"
OUT="$(cd "$(dirname "$0")/../screenshots/fr-FR/iphone-6.7" && pwd)"
mkdir -p "$OUT"

if lsof -i :8765 >/dev/null 2>&1; then
  echo "Serveur :8765 déjà actif"
else
  (cd "$PREVIEW" && python3 -m http.server 8765 --bind 127.0.0.1) &
  sleep 1
fi

if command -v node >/dev/null && node -e "import('playwright')" 2>/dev/null; then
  (cd "$PREVIEW" && npm init -y >/dev/null 2>&1; npm install playwright >/dev/null 2>&1; node capture-screenshots.mjs)
else
  echo "Installez playwright (npm install playwright) ou utilisez Cursor Playwright MCP avec capture-screenshots.mjs"
  exit 1
fi

for f in "$OUT"/*.png; do
  sips -z 2796 1290 "$f" >/dev/null
done
echo "OK → $OUT (1290×2796)"
