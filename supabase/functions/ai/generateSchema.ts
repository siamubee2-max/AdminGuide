// Contrat d'entrée de `POST /ai/generate-response`.
//
// Pourquoi ce module : `handleGenerateResponse` interpolait `document.*` et
// `userInfo.*` tels quels dans un prompt Anthropic. Le corps accepté monte à
// 15 Mo (MAX_BODY_BYTES) et aucune longueur de champ n'était bornée : un
// appelant avec la clé d'app pouvait donc (a) injecter des instructions dans le
// prompt et (b) faire payer une complétion de plusieurs millions de tokens par
// requête. Ce module ramène la charge utile à un contrat fermé AVANT tout appel
// payant.
//
// Il est pur (aucune I/O) pour être testé avec `deno test`.
//
// Choix : on REJETTE un champ trop long au lieu de le tronquer. Un nom ou une
// adresse tronqués produisent une lettre fausse — mieux vaut une erreur 400
// explicite qu'un courrier administratif incorrect envoyé à un organisme.

export interface GenerateDocument {
  type: string;
  organisme: string;
  titre: string;
  action: string;
  montant: string | null;
  dateLimite: string | null;
}

export interface GenerateUser {
  prenom: string;
  nom: string;
  adresse: string;
}

export interface GenerateInput {
  document: GenerateDocument;
  userInfo: GenerateUser;
  language: string;
}

export type ValidationResult =
  | { ok: true; value: GenerateInput }
  | { ok: false; error: string };

// Longueurs maximales par champ. Généreuses pour du contenu réel (un titre de
// courrier fait rarement plus de 200 caractères), très en dessous de ce qui
// permettrait une bombe de coût.
export const FIELD_LIMITS = {
  type: 60,
  organisme: 120,
  titre: 200,
  action: 500,
  montant: 40,
  dateLimite: 40,
  prenom: 100,
  nom: 100,
  adresse: 300,
} as const;

// Plafond du prompt assemblé (tout compris). Volontairement inférieur à la somme
// des limites par champ (1 460) : un document réel tient en ~400 caractères, donc
// ce plafond n'écarte que des charges utiles anormalement gonflées. Bien plus bas
// que MAX_BODY_BYTES : le corps peut porter des champs inutilisés (contenuBrut),
// pas le prompt.
export const MAX_PROMPT_CHARS = 1_200;

// Langues servies par les prompts (miroir de LANG_NAMES dans index.ts).
const LANGUAGES = new Set(["fr", "en", "es", "de", "it", "pt", "ja"]);

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * Nettoie une chaîne : retire les caractères de contrôle (sauf espace), les
 * espaces de bord, et refuse les chaînes vides. `undefined`/`null` -> null.
 */
function cleanString(raw: unknown, max: number): string | null {
  if (typeof raw !== "string") return null;
  // eslint-disable-next-line no-control-regex
  const text = raw.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g, " ").trim();
  if (!text) return null;
  if (text.length > max) return null;
  return text;
}

function requiredString(
  raw: unknown,
  field: keyof typeof FIELD_LIMITS,
): { ok: true; value: string } | { ok: false; error: string } {
  const value = cleanString(raw, FIELD_LIMITS[field]);
  if (value === null) {
    return { ok: false, error: `${field} must be a non-empty string of at most ${FIELD_LIMITS[field]} characters` };
  }
  return { ok: true, value };
}

function optionalString(
  raw: unknown,
  field: keyof typeof FIELD_LIMITS,
): { ok: true; value: string | null } | { ok: false; error: string } {
  if (raw === undefined || raw === null || raw === "") return { ok: true, value: null };
  const value = cleanString(raw, FIELD_LIMITS[field]);
  if (value === null) {
    return { ok: false, error: `${field} must be a string of at most ${FIELD_LIMITS[field]} characters` };
  }
  return { ok: true, value };
}

/**
 * Valide et normalise la charge utile de `/generate-response`.
 * Ne lève jamais : renvoie un résultat discriminé.
 */
export function validateGenerateRequest(raw: unknown): ValidationResult {
  if (!isRecord(raw)) return { ok: false, error: "body must be a JSON object" };
  if (!isRecord(raw.document)) return { ok: false, error: "document is required" };
  if (!isRecord(raw.userInfo)) return { ok: false, error: "userInfo is required" };

  const doc = raw.document;
  const user = raw.userInfo;

  const type = requiredString(doc.type, "type");
  if (!type.ok) return type;
  const organisme = requiredString(doc.organisme, "organisme");
  if (!organisme.ok) return organisme;
  const titre = requiredString(doc.titre, "titre");
  if (!titre.ok) return titre;
  const action = requiredString(doc.action, "action");
  if (!action.ok) return action;
  const montant = optionalString(doc.montant, "montant");
  if (!montant.ok) return montant;
  const dateLimite = optionalString(doc.dateLimite, "dateLimite");
  if (!dateLimite.ok) return dateLimite;

  const prenom = requiredString(user.prenom, "prenom");
  if (!prenom.ok) return prenom;
  const nom = requiredString(user.nom, "nom");
  if (!nom.ok) return nom;
  const adresse = requiredString(user.adresse, "adresse");
  if (!adresse.ok) return adresse;

  const language = typeof raw.language === "string" && LANGUAGES.has(raw.language)
    ? raw.language
    : "fr";

  const value: GenerateInput = {
    document: {
      type: type.value,
      organisme: organisme.value,
      titre: titre.value,
      action: action.value,
      montant: montant.value,
      dateLimite: dateLimite.value,
    },
    userInfo: { prenom: prenom.value, nom: nom.value, adresse: adresse.value },
    language,
  };

  const total = value.document.type.length + value.document.organisme.length +
    value.document.titre.length + value.document.action.length +
    (value.document.montant?.length ?? 0) + (value.document.dateLimite?.length ?? 0) +
    value.userInfo.prenom.length + value.userInfo.nom.length + value.userInfo.adresse.length;
  if (total > MAX_PROMPT_CHARS) {
    return { ok: false, error: `combined fields exceed ${MAX_PROMPT_CHARS} characters` };
  }

  return { ok: true, value };
}
