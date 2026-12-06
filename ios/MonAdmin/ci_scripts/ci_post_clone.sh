#!/bin/sh
# ─────────────────────────────────────────────────────────────────────────────
# Xcode Cloud — exécuté après le clone, avant la résolution des dépendances.
#
# Rôle : matérialiser `ios/MonAdmin/Config.xcconfig`, que le projet référence
# désormais (configFiles dans project.yml). Ce fichier porte les URLs et clés
# lues par Info.plist via `$(SUPABASE_URL)`, `$(APP_API_KEY)`, etc.
#
# Sans lui, le build Xcode Cloud produit une app aux clés VIDES : elle ne
# synchronise rien, n'appelle aucune IA et retombe silencieusement sur le mock.
# Un build qui « réussit » mais livre une app morte est pire qu'un échec : ce
# script REFUSE de continuer si une variable indispensable manque.
#
# Variables à définir dans le workflow Xcode Cloud (Environment Variables) :
#   SUPABASE_URL            https://<ref>.supabase.co
#   SUPABASE_ANON_KEY       clé anon (publique)
#   ADMIN_API_BASE_URL      backend Hono
#   AI_API_BASE_URL         …/functions/v1
#   APP_API_KEY             clé partagée app ↔ Edge Function
#   REVENUECAT_API_KEY      clé SDK publique appl_…
#
# Ce sont des valeurs d'app (publiques ou embarquées de toute façon dans l'IPA),
# jamais des secrets serveur : ne mettez ici ni service_role, ni clé Anthropic.
# ─────────────────────────────────────────────────────────────────────────────
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
PROJECT_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
cd "$PROJECT_DIR"

require() {
  eval "value=\${$1:-}"
  if [ -z "$value" ]; then
    echo "error: variable Xcode Cloud manquante : $1" >&2
    echo "note: renseignez-la dans le workflow (Environment → Environment Variables)." >&2
    exit 1
  fi
}

require SUPABASE_URL
require SUPABASE_ANON_KEY
require ADMIN_API_BASE_URL
require AI_API_BASE_URL
require APP_API_KEY

# Un xcconfig traite « // » comme un commentaire : « https://x » devient
# « https: ». On insère `$()` entre les deux barres pour restituer l'URL.
escape_url() { printf '%s' "$1" | sed 's|://|:/$()/|'; }
SUPABASE_URL_ESC=$(escape_url "$SUPABASE_URL")
ADMIN_URL_ESC=$(escape_url "$ADMIN_API_BASE_URL")
AI_URL_ESC=$(escape_url "$AI_API_BASE_URL")

cat > Config.xcconfig <<EOF
// Généré par ci_scripts/ci_post_clone.sh — ne pas committer.
SUPABASE_URL = $SUPABASE_URL_ESC
SUPABASE_ANON_KEY = $SUPABASE_ANON_KEY
ADMIN_API_BASE_URL = $ADMIN_URL_ESC
AI_API_BASE_URL = $AI_URL_ESC
APP_API_KEY = $APP_API_KEY
REVENUECAT_API_KEY = ${REVENUECAT_API_KEY:-}
EOF

echo "Config.xcconfig écrit ($(wc -l < Config.xcconfig | tr -d ' ') lignes) pour le build Xcode Cloud."
