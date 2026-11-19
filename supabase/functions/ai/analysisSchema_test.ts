import { assertEquals } from "jsr:@std/assert@1";
import {
  applySafetyRules,
  normalizeAnalysis,
  sanitizeActions,
  sanitizeFamilySummary,
  sanitizeRiskLevel,
  sanitizeSignals,
} from "./analysisSchema.ts";

Deno.test("sanitizeActions garde les codes connus, sans doublon, au plus 3", () => {
  assertEquals(
    sanitizeActions(["Payer", "payer", "inventé", "envoyer", "contester", "ignorer"]),
    ["payer", "envoyer", "contester"],
  );
});

Deno.test("sanitizeActions renvoie vide pour une entrée non tableau", () => {
  assertEquals(sanitizeActions("payer"), []);
  assertEquals(sanitizeActions(null), []);
});

Deno.test("sanitizeSignals coupe, ignore les vides et limite à 5", () => {
  const long = "x".repeat(500);
  const out = sanitizeSignals(["  Carte cadeau  ", "", 42, long, "a", "b", "c", "d"]);
  assertEquals(out.length, 5);
  assertEquals(out[0], "Carte cadeau");
  assertEquals(out[1].length, 200);
});

Deno.test("sanitizeRiskLevel refuse les valeurs inconnues", () => {
  assertEquals(sanitizeRiskLevel("eleve"), "eleve");
  assertEquals(sanitizeRiskLevel("critique"), null);
  assertEquals(sanitizeRiskLevel(undefined), null);
});

Deno.test("sanitizeFamilySummary renvoie null pour une chaîne vide", () => {
  assertEquals(sanitizeFamilySummary("   "), null);
  assertEquals(sanitizeFamilySummary("Résumé"), "Résumé");
});

Deno.test("risque élevé : la vérification passe avant le paiement, sans supprimer le paiement", () => {
  assertEquals(
    applySafetyRules(["payer", "envoyer"], "eleve"),
    ["verifier_arnaque", "payer", "envoyer"],
  );
});

Deno.test("risque élevé sans action : on propose de vérifier", () => {
  assertEquals(applySafetyRules([], "eleve"), ["verifier_arnaque"]);
});

Deno.test("risque élevé déjà couvert : l'ordre est respecté", () => {
  assertEquals(
    applySafetyRules(["payer", "verifier_arnaque"], "eleve"),
    ["verifier_arnaque", "payer"],
  );
});

Deno.test("risque non élevé : le paiement reste en tête", () => {
  assertEquals(applySafetyRules(["payer"], "a_verifier"), ["payer"]);
  assertEquals(applySafetyRules(["payer"], null), ["payer"]);
});

Deno.test("analyse ancienne (sans nouveaux champs) : valeurs neutres, champs existants conservés", () => {
  const legacy = {
    type: "Facture",
    organisme: "EDF",
    titre: "Facture juin",
    urgence: "vert",
    action: "Conserver pour vos archives",
  };
  const out = normalizeAnalysis(legacy) as Record<string, unknown>;
  assertEquals(out.type, "Facture");
  assertEquals(out.action, "Conserver pour vos archives");
  assertEquals(out.actions, []);
  assertEquals(out.actionPrincipale, null);
  assertEquals(out.niveauRisque, null);
  assertEquals(out.signauxRisque, []);
  assertEquals(out.resumeProche, null);
});

Deno.test("analyse complète : actionPrincipale suit la première action", () => {
  const out = normalizeAnalysis({
    actions: ["envoyer", "payer"],
    niveauRisque: "aucun",
    signauxRisque: [],
    resumeProche: "  Facture CPAM à envoyer avant le 15 juin.  ",
  }) as Record<string, unknown>;
  assertEquals(out.actionPrincipale, "envoyer");
  assertEquals(out.resumeProche, "Facture CPAM à envoyer avant le 15 juin.");
});

Deno.test("normalizeAnalysis laisse passer une valeur non objet sans la modifier", () => {
  assertEquals(normalizeAnalysis(null), null);
  assertEquals(normalizeAnalysis(["a"]), ["a"]);
});

Deno.test("cas d'arnaque : paiement par carte cadeau, risque élevé, paiement pas en premier", () => {
  const out = normalizeAnalysis({
    actions: ["payer"],
    niveauRisque: "eleve",
    signauxRisque: ["Paiement demandé par carte cadeau", "Menace de poursuites sous 24 h"],
  }) as Record<string, unknown>;
  assertEquals(out.actions, ["verifier_arnaque", "payer"]);
  assertEquals(out.actionPrincipale, "verifier_arnaque");
  assertEquals((out.signauxRisque as string[]).length, 2);
});
