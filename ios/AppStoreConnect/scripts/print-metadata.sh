#!/usr/bin/env bash
# Affiche les champs App Store Connect pour copier-coller (locale: fr-FR | en-US)
set -euo pipefail
LOCALE="${1:-fr-FR}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$ROOT/metadata/$LOCALE"

if [[ ! -d "$DIR" ]]; then
  echo "Locale inconnue: $LOCALE" >&2
  exit 1
fi

echo "=== MonAdmin App Store Connect — $LOCALE ==="
echo ""
for f in name subtitle promotional_text keywords support_url marketing_url privacy_policy_url release_notes description; do
  if [[ -f "$DIR/$f.txt" ]]; then
    echo "--- $f ---"
    cat "$DIR/$f.txt"
    echo ""
  fi
done
