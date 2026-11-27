#!/usr/bin/env bash
# AdminGuide — Deploy backend Supabase changes (migration + fonction Edge ai)
#
# Usage:
#   ./deploy.sh              Migration SQL + déploiement de la fonction Edge.
#   ./deploy.sh --check      N'exécute rien : vérifie juste secrets/link.
#
# Prérequis :
#   - Supabase CLI installé (npm install -g supabase)
#   - SUPABASE_ACCESS_TOKEN exporté dans l'environnement (Personal Access
#     Token créé sur supabase.com/dashboard/account/tokens — PAS la
#     service_role key), ou déjà connecté via `supabase login`.
#   - Réseau capable d'atteindre api.supabase.com et *.supabase.co (certains
#     environnements sandbox/CI bloquent ces hôtes par politique).
#
# Secrets requis côté fonction Edge (voir backend/.env.example pour le détail
# de qui les utilise) : ANTHROPIC_API_KEY, OPENAI_API_KEY, APP_API_KEY,
# SUPABASE_URL, SUPABASE_ANON_KEY. Le script les liste mais ne les fixe pas
# automatiquement — les valeurs sont sensibles et ne doivent pas transiter
# par un script committé.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_REF="xoabtsjflcbmurmmaezx"
CHECK_ONLY=0

case "${1:-}" in
  --check) CHECK_ONLY=1 ;;
  "")      ;;
  *) echo "ERROR: argument inconnu '$1' (utilisez --check ou rien)"; exit 1 ;;
esac

command -v supabase >/dev/null 2>&1 || {
  echo "ERROR: Supabase CLI introuvable. Installez-le : npm install -g supabase"
  exit 1
}

echo "🔗  Lien vers le projet ${PROJECT_REF}…"
supabase link --project-ref "$PROJECT_REF" --workdir "$SCRIPT_DIR/.."

echo
echo "🔑  Secrets actuellement configurés :"
supabase secrets list --project-ref "$PROJECT_REF"

REQUIRED_SECRETS=(ANTHROPIC_API_KEY OPENAI_API_KEY APP_API_KEY SUPABASE_URL SUPABASE_ANON_KEY)
# Optionnels — rate limiting de l'endpoint (audit 27/11/2026, finding H1).
# Défauts dans le code : 30 req/min par IP, 10 req/min par utilisateur.
OPTIONAL_SECRETS=(RATE_LIMIT_IP_PER_MIN RATE_LIMIT_USER_PER_MIN ENFORCE_SCAN_QUOTA APP_ATTEST_ENFORCE)
echo
echo "   Requis par supabase/functions/ai : ${REQUIRED_SECRETS[*]}"
echo "   Manquants ? supabase secrets set NOM=valeur --project-ref $PROJECT_REF"

if [[ $CHECK_ONLY -eq 1 ]]; then
  echo
  echo "✅  --check : rien d'autre exécuté."
  exit 0
fi

echo
echo "📦  Application des migrations (dont 20260804_premium_scan_bypass.sql)…"
supabase db push --workdir "$SCRIPT_DIR/.."

echo
echo "🚀  Déploiement de la fonction Edge 'ai'…"
# --no-verify-jwt : l'auth de cet endpoint passe par le header X-App-Key
# (contrat partagé avec l'app), pas par un JWT Supabase — voir le
# commentaire en tête de supabase/functions/ai/index.ts.
supabase functions deploy ai --no-verify-jwt --project-ref "$PROJECT_REF"

echo
echo "✅  Déploiement terminé."
echo "   Rate limiting : RATE_LIMIT_IP_PER_MIN / RATE_LIMIT_USER_PER_MIN (défauts 30/10)."
echo "   Rappel : ENFORCE_SCAN_QUOTA et APP_ATTEST_ENFORCE doivent rester"
echo "   NON définis pour l'instant (mode monitor) — voir"
echo "   supabase/functions/ai/APP_ATTEST_ROLLOUT.md pour la suite du rollout."
