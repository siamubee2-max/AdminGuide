#!/usr/bin/env bash
# AdminGuide — Deploy backend Supabase changes (migrations + fonctions Edge)
#
# Usage:
#   ./deploy.sh              Migrations SQL + déploiement des fonctions Edge.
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
# Secrets (voir backend/.env.example) — le script les liste et vérifie leur
# PRÉSENCE, mais ne les fixe jamais : les valeurs sont sensibles et ne doivent
# pas transiter par un script committé.
#   requis            : ANTHROPIC_API_KEY, OPENAI_API_KEY, APP_API_KEY,
#                       SUPABASE_URL, SUPABASE_ANON_KEY
#   rotation app       : APP_API_KEY_SECONDARY (clé temporaire acceptée par l'IA)
#   App Attest        : APP_TEAM_ID, APP_BUNDLE_ID, APPLE_APP_ATTEST_ROOT_CA_PEM
#   webhook RevenueCat: REVENUECAT_WEBHOOK_AUTH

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
SECRETS_OUT="$(supabase secrets list --project-ref "$PROJECT_REF" 2>/dev/null || true)"
if [[ -n "$SECRETS_OUT" ]]; then
  echo "$SECRETS_OUT"
else
  echo "   (liste indisponible — vérification des secrets ignorée)"
fi

# Sans ces trois-là, la fonction ne peut pas servir : APP_API_KEY absent coupe
# tout (fail closed), les deux autres viennent de la plateforme.
CORE_SECRETS=(APP_API_KEY SUPABASE_URL SUPABASE_ANON_KEY)
# Clés fournisseurs : il en faut AU MOINS UNE. `analyze` et `generate-response`
# utilisent Anthropic si présent, sinon OpenAI ; `speech-to-text` et
# `text-to-speech` passent obligatoirement par OpenAI (Whisper / tts-1).
AI_SECRETS=(ANTHROPIC_API_KEY OPENAI_API_KEY)
# Nécessaires pour que la VÉRIFICATION App Attest soit réelle. Sans racine
# Apple, la chaîne n'est pas validée et une attestation forgée est acceptée
# (PoC du 03/12/2026) : ne jamais activer APP_ATTEST_ENFORCE sans elle.
ATTEST_SECRETS=(APP_TEAM_ID APP_BUNDLE_ID APPLE_APP_ATTEST_ROOT_CA_PEM)
# Optionnels — réglages de l'endpoint.
OPTIONAL_SECRETS=(
  RATE_LIMIT_IP_PER_MIN RATE_LIMIT_USER_PER_MIN
  ENFORCE_SCAN_QUOTA QUOTA_FAIL_CLOSED
  APP_ATTEST_ENFORCE
  APP_API_KEY_SECONDARY
  REVENUECAT_WEBHOOK_AUTH
)

echo
echo "   Requis (cœur)                   : ${CORE_SECRETS[*]}"
echo "   Requis (au moins une clé IA)    : ${AI_SECRETS[*]}"
echo "   Requis pour App Attest          : ${ATTEST_SECRETS[*]}"
echo "   Manquants ? supabase secrets set NOM=valeur --project-ref $PROJECT_REF"

secret_present() {
  local name="$1"
  [[ -n "$SECRETS_OUT" ]] || return 0   # liste indisponible : on ne bloque pas
  grep -qE "(^|[[:space:]])${name}([[:space:]]|$)" <<<"$SECRETS_OUT"
}

if [[ -n "$SECRETS_OUT" ]]; then
  missing_core=()
  for name in "${CORE_SECRETS[@]}"; do
    secret_present "$name" || missing_core+=("$name")
  done
  if ((${#missing_core[@]})); then
    echo
    echo "❌  Secrets indispensables absents : ${missing_core[*]}"
    echo "    Déploiement refusé (la fonction serait inutilisable ou ouverte)."
    exit 1
  fi

  have_anthropic=0
  have_openai=0
  # `if` explicite : avec `set -e`, un `secret_present X && var=1` ferait sortir
  # le script quand la clé est absente (la liste renvoie 1).
  if secret_present ANTHROPIC_API_KEY; then have_anthropic=1; fi
  if secret_present OPENAI_API_KEY; then have_openai=1; fi
  if ((have_anthropic + have_openai == 0)); then
    echo
    echo "❌  Aucune clé fournisseur IA (ANTHROPIC_API_KEY ou OPENAI_API_KEY)."
    echo "    /ai/analyze répondrait 503 « AI service not configured » : l'app"
    echo "    retomberait sur l'analyse embarquée (iOS 26) ou sur le mock."
    echo "    → supabase secrets set OPENAI_API_KEY=... --project-ref $PROJECT_REF"
    exit 1
  fi
  if ((have_openai == 0)); then
    echo
    echo "⚠️   ANTHROPIC_API_KEY seule : l'analyse et la rédaction fonctionnent,"
    echo "    mais /ai/speech-to-text et /ai/text-to-speech (Whisper, tts-1)"
    echo "    renverront 503. Le mode vocal de l'app sera muet."
  fi

  missing_attest=()
  for name in "${ATTEST_SECRETS[@]}"; do
    secret_present "$name" || missing_attest+=("$name")
  done
  if ((${#missing_attest[@]})); then
    echo
    echo "⚠️   App Attest incomplet : ${missing_attest[*]}"
    if secret_present APP_ATTEST_ENFORCE; then
      echo "    APP_ATTEST_ENFORCE est défini SANS racine Apple : les attestations"
      echo "    sont forgeables. L'endpoint répondra 503 (fail-secure) tant que"
      echo "    APPLE_APP_ATTEST_ROOT_CA_PEM n'est pas configuré."
    else
      echo "    Mode monitor : sans conséquence, mais l'attestation ne prouve rien."
    fi
  fi
fi

if [[ $CHECK_ONLY -eq 1 ]]; then
  echo
  echo "✅  --check : rien d'autre exécuté."
  exit 0
fi

echo
echo "📦  Application des migrations…"
supabase db push --workdir "$SCRIPT_DIR/.."

echo
echo "🚀  Déploiement de la fonction Edge 'ai'…"
# --no-verify-jwt : l'auth de cet endpoint passe par le header X-App-Key
# (contrat partagé avec l'app), pas par un JWT Supabase — voir le
# commentaire en tête de supabase/functions/ai/index.ts.
supabase functions deploy ai --no-verify-jwt --project-ref "$PROJECT_REF"

# Webhook RevenueCat : même contrainte (RevenueCat ne peut pas envoyer de JWT
# Supabase) ; l'auth est un secret partagé dans le header Authorization.
if [[ -d "$SCRIPT_DIR/functions/revenuecat" ]]; then
  echo
  echo "🚀  Déploiement de la fonction Edge 'revenuecat'…"
  supabase functions deploy revenuecat --no-verify-jwt --project-ref "$PROJECT_REF"
fi

echo
echo "✅  Déploiement terminé."
echo "   Rate limiting : RATE_LIMIT_IP_PER_MIN / RATE_LIMIT_USER_PER_MIN (défauts 30/10)."
echo "   Quota        : ENFORCE_SCAN_QUOTA=true active la limite serveur ;"
echo "                  QUOTA_FAIL_CLOSED=true renvoie 503 si l'appel RPC échoue"
echo "                  (défaut : laisser passer, le quota est un contrôle de"
echo "                  facturation, pas une frontière de sécurité)."
echo "   App Attest   : ne passer APP_ATTEST_ENFORCE=true qu'APRÈS avoir défini"
echo "                  APPLE_APP_ATTEST_ROOT_CA_PEM — voir"
echo "                  supabase/functions/ai/APP_ATTEST_ROLLOUT.md."
