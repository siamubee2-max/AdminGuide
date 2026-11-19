// Contrat des champs « 6 questions » ajoutés à l'analyse d'un document.
//
// Ce module ramène la sortie brute du modèle à un format sûr avant qu'elle ne
// parte vers l'app. Il est pur (aucune I/O) pour pouvoir être testé avec
// `deno test`. Les codes ci-dessous sont des identifiants stables : l'app iOS
// les décode dans `DocumentAction` et `ScamRiskLevel`. Ne pas les traduire.

export const ACTION_CODES = [
  "payer",
  "envoyer",
  "contester",
  "appeler",
  "conserver",
  "prendre_rdv",
  "fournir_justificatif",
  "verifier_arnaque",
  "ignorer",
] as const;
export type ActionCode = (typeof ACTION_CODES)[number];

export const RISK_LEVELS = ["aucun", "a_verifier", "eleve"] as const;
export type RiskLevel = (typeof RISK_LEVELS)[number];

const MAX_ACTIONS = 3;
const MAX_SIGNALS = 5;
const MAX_SIGNAL_CHARS = 200;
const MAX_FAMILY_SUMMARY_CHARS = 400;

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/** Garde les codes connus, sans doublon, dans l'ordre reçu, au plus 3. */
export function sanitizeActions(raw: unknown): ActionCode[] {
  if (!Array.isArray(raw)) return [];
  const out: ActionCode[] = [];
  for (const item of raw) {
    if (typeof item !== "string") continue;
    const code = item.trim().toLowerCase();
    if ((ACTION_CODES as readonly string[]).includes(code) && !out.includes(code as ActionCode)) {
      out.push(code as ActionCode);
    }
    if (out.length === MAX_ACTIONS) break;
  }
  return out;
}

/** Signaux de risque : phrases courtes, au plus 5, au plus 200 caractères chacune. */
export function sanitizeSignals(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  const out: string[] = [];
  for (const item of raw) {
    if (typeof item !== "string") continue;
    const text = item.trim().slice(0, MAX_SIGNAL_CHARS);
    if (text) out.push(text);
    if (out.length === MAX_SIGNALS) break;
  }
  return out;
}

/** Valeur inconnue ou absente -> null (« non évalué »), jamais une valeur inventée. */
export function sanitizeRiskLevel(raw: unknown): RiskLevel | null {
  return typeof raw === "string" && (RISK_LEVELS as readonly string[]).includes(raw)
    ? (raw as RiskLevel)
    : null;
}

export function sanitizeFamilySummary(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const text = raw.trim().slice(0, MAX_FAMILY_SUMMARY_CHARS);
  return text || null;
}

/**
 * Garde-fou « ne pas auto-payer » : en cas de risque élevé, la vérification
 * passe avant le paiement. Le paiement reste possible, mais après contrôle et
 * à l'initiative de la personne.
 */
export function applySafetyRules(actions: ActionCode[], risk: RiskLevel | null): ActionCode[] {
  if (risk !== "eleve") return actions;
  const first: ActionCode = "verifier_arnaque";
  const rest: ActionCode[] = actions.filter((a) => a !== first);
  return [first, ...rest].slice(0, MAX_ACTIONS);
}

/**
 * Normalise une analyse brute. Les champs existants (type, titre, montant...)
 * sont conservés tels quels. Une analyse ancienne, sans les nouveaux champs,
 * reçoit des valeurs neutres : `actions` vide, `niveauRisque` null.
 */
export function normalizeAnalysis(raw: unknown): unknown {
  if (!isRecord(raw)) return raw;

  const niveauRisque = sanitizeRiskLevel(raw.niveauRisque);
  const actions = applySafetyRules(sanitizeActions(raw.actions), niveauRisque);

  return {
    ...raw,
    actions,
    actionPrincipale: actions[0] ?? null,
    niveauRisque,
    signauxRisque: sanitizeSignals(raw.signauxRisque),
    resumeProche: sanitizeFamilySummary(raw.resumeProche),
  };
}
