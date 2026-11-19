# Passation AdminGuide : analyse « 6 questions », affichage iOS et état du travail

Document de reprise pour un autre agent (harness DeepSeek ou autre). Il dit ce qui a été fait, comment c'est vérifié, ce qui reste, et les pièges. État au **19 novembre 2026**.

Langue de travail avec le propriétaire du dépôt : **français** (réponses, messages de commit, descriptions de PR).

---

## 1. Objectif

Ajouter à AdminGuide (app iOS qui scanne un courrier et l'explique simplement à un senior) les réponses aux **6 questions** par document :

1. C'est quoi ?
2. C'est urgent ?
3. C'est une arnaque ?
4. Je dois faire quoi ?
5. Comment ?
6. Qui peut m'aider ?

Contraintes voulues par le propriétaire : **ne jamais auto-payer**, afficher des **signaux de risque et jamais un verdict**, accessibilité forte (public senior).

## 2. Ce qui a été discuté avant le code

- Analyse du marché américain des seniors (assistant vocal familial sur iOS). Les chiffres cités (AARP, Forbes, prix de concurrents) **n'ont pas été recoupés** avec leurs sources primaires.
- Limites techniques iOS établies : une app tierce ne peut ni analyser l'audio d'un appel, ni afficher un avertissement par-dessus une autre app, ni remplacer l'écran d'accueil. Les points d'accroche réels sont Call Directory, Live Caller ID Lookup, SMS Filter, App Intents.
- Un **cadrage** a été rédigé : https://claude.ai/artifact/9inHUws38Ae5uSxDpPECTY (13 sections : cible, hypothèses, périmètre MVP, contraintes iOS, réglementation, concurrence, métriques, risques, plan de validation, décisions).
- Le propriétaire a collé un « dossier de conception » (ASO, Composio, CloudKit). Il **ne correspondait pas** à la conversation ni au dépôt (voir §8).

## 3. Carte du dépôt (pertinent)

| Chemin | Rôle |
|---|---|
| `supabase/functions/ai/index.ts` | Fonction Edge (Deno) : analyse d'image par IA, réponse, voix. Prompts FR et autres langues. |
| `supabase/functions/ai/analysisSchema.ts` | **Nouveau.** Validation pure des champs « 6 questions ». |
| `supabase/functions/ai/analysisSchema_test.ts` | **Nouveau.** 13 tests Deno. |
| `ios/MonAdmin/MonAdmin/Models/DocumentAction.swift` | **Nouveau.** Enums `DocumentAction` (9 actions) et `ScamRiskLevel`. |
| `ios/MonAdmin/MonAdmin/Models/AdminDocument.swift` | Modèle de document, 4 champs optionnels ajoutés, `hasInsights`. |
| `ios/MonAdmin/MonAdmin/Services/AIService.swift` | `AnalysisResult` : décodage tolérant des nouveaux champs. |
| `ios/MonAdmin/MonAdmin/Views/Shared/AnalysisInsightViews.swift` | **Nouveau.** `RiskBanner`, `ActionsCard`, `FamilySummaryCard`. |
| `ios/MonAdmin/MonAdmin/Views/Scanner/AnalysisResultView.swift` | Écran de résultat après scan. |
| `ios/MonAdmin/MonAdmin/Views/Documents/DocumentsView.swift` | Fiche d'un document (`DocumentDetailView`). |
| `ios/MonAdmin/MonAdmin/Stores/DocumentStore.swift` | Persistance, synchro Supabase, `mergingLocalInsights`. |
| `ios/MonAdmin/MonAdmin/L10n/L10n.swift` | Traductions fr, en, es, de, it, pt (dictionnaires de clés). |
| `ios/MonAdmin/ADminGuideUnitTests/LogicTests.swift` | Tests unitaires XCTest. |
| `scripts/check-l10n-parity.py` | Contrôle de parité des traductions (lancé par la CI). |
| `docs/SPEC-analyse-6-questions.md` | Spec : statut par question, décisions, ASO, limites. |
| `.github/workflows/ci.yml` | 4 jobs : Edge (deno check + tests), Backend (typecheck), Traductions et web, iOS (build et tests). |

Remarques : le dossier iOS s'appelle `MonAdmin` (ancien nom), l'app s'appelle AdminGuide. `.github/copilot-instructions.md` décrit une app Expo qui n'existe plus : ne pas s'y fier.

## 4. Ce qui est fait

### 4.1 Serveur (PR #17, **fusionnée** dans `main`, commit `1ba11e3`)

Nouveaux champs de la réponse d'analyse, tous optionnels, rétrocompatibles :

| Champ JSON | Type | Sens |
|---|---|---|
| `actions` | liste de codes, 0 à 3 | Actions proposées, la plus utile d'abord |
| `actionPrincipale` | code ou `null` | Calculé côté serveur : première action |
| `niveauRisque` | `aucun`, `a_verifier`, `eleve` ou `null` | `null` = non évalué, **jamais** converti en `aucun` |
| `signauxRisque` | liste de phrases | 5 maximum, 200 caractères chacune |
| `resumeProche` | texte ou `null` | Résumé pour un proche, 400 caractères maximum |

Codes d'action (identiques dans toutes les langues, ne pas traduire) : `payer`, `envoyer`, `contester`, `appeler`, `conserver`, `prendre_rdv`, `fournir_justificatif`, `verifier_arnaque`, `ignorer`.

Garde-fous (dans `analysisSchema.ts`, `applySafetyRules`) :
- En risque `eleve`, `verifier_arnaque` passe **toujours en premier** ; `payer` reste possible après. Un test avait révélé un bug initial (le code ne forçait pas la vérification quand elle était absente) : corrigé.
- Valeurs inconnues ignorées, jamais inventées.

Prompts (FR et autres langues dans `index.ts`) : le modèle doit parler de « signaux de risque », ne jamais affirmer une arnaque, **ne jamais donner de lien, de numéro de téléphone ni d'adresse** (il nomme seulement l'organisme officiel), ne jamais pousser au paiement.

### 4.2 iOS (PR #18, **ouverte en brouillon**)

- Affichage dans l'écran de résultat et dans la fiche d'un document :
  - `RiskBanner` : icône + titre + conseil + signaux + pied. Masqué si le niveau est `aucun` ou `nil`.
  - `ActionsCard` : actions, la première en gras.
  - `FamilySummaryCard` : résumé + `ShareLink` (feuille de partage du système, la personne choisit le destinataire).
- 17 clés de traduction dans les 6 langues (`risk.*`, `result.actions_title`, `result.family_summary_*`, `action.*`). Total : 237 clés × 6 langues.
- **Persistance** : les champs sont copiés à l'enregistrement (`addFromAnalysis`). La table distante `documents` ne les porte pas, et `load()` ainsi que `reloadAfterRemoteSave()` remplaçaient les documents locaux par les versions serveur. `DocumentStore.mergingLocalInsights` reprend les champs du cache local par clé `titre|organisme|dateAjout`. C'est un palliatif, à retirer quand le schéma distant les stockera.
- 7 tests XCTest ajoutés (décodage tolérant, niveau inconnu, libellés, 3 tests de fusion).

### 4.3 Correction de contraste (commit `bf3250d`, poussée sur la PR #18)

Voir §5.3. Titre et pied du bandeau passent en couleur de texte principale ; seule l'icône garde la teinte.

## 5. Vérifications

### 5.1 Ce qui a tourné

| Contrôle | Résultat |
|---|---|
| `deno check index.ts appAttest.ts` (local et CI) | OK |
| `deno test` (App Attest + analyse), local | 17 tests réussis |
| `python3 scripts/check-l10n-parity.py` | OK, 237 clés × 6 langues |
| CI de la PR #17 | 4 jobs verts |
| CI de la PR #18 sur `c8c1502` | 4 jobs verts, dont « iOS — build & tests unitaires » (compilation Swift réussie) |
| CI de la PR #18 sur `bf3250d` | **En attente au moment de l'écriture** (à vérifier) |

### 5.2 Ce qui n'a PAS été fait

- Aucun test sur **appareil réel** : le propriétaire a proposé son iPhone branché, mais aucun ordinateur n'était connecté à la session (`list_computer_folders` renvoyait vide).
- Aucun rendu SwiftUI réel (simulateur) : Dynamic Type, VoiceOver, mode sombre sont **non vérifiés sur la vraie app**.
- **Qualité du prompt sur de vrais documents : non évaluée** (aucune clé API dans l'environnement).
- La fonction Edge modifiée **n'est pas déployée** : le déploiement Supabase (`supabase/deploy.sh`) n'a pas été lancé. En production, un scan ne renverra donc pas encore ces champs.

### 5.3 Contrôle visuel avec Playwright (maquette HTML)

Script : `docs/handoff/ui_check_insights.cjs` (voir §10). Il reproduit la mise en page SwiftUI en HTML avec les couleurs du thème Ink (`InkTheme.swift`) et les **vraies traductions** lues dans `L10n.swift`, puis capture et mesure. **C'est une approximation HTML, pas le rendu SwiftUI.**

Résultats de contraste (WCAG AA : 4,5 pour du texte courant, 3 pour du gros texte et pour les éléments graphiques) :

| Élément | Avant correction | Après correction |
|---|---|---|
| Titre du bandeau, danger, mode clair | 3,86 | 14,14 |
| Titre du bandeau, orange, mode clair | **2,69** (échec) | 14,95 |
| Pied du bandeau (gris secondaire), mode clair | 3,86 / 4,08 (échec) | 14,14 / 14,95 |
| Icône et bordure orange, mode clair | n/a | 3,05 (passe de peu) |
| Mode sombre, tous les textes du bandeau | ≥ 6,0 | ≥ 14,9 |
| Bouton « Envoyer ce résumé », mode clair | 4,18 | 4,18 (non corrigé) |
| Bouton « Envoyer ce résumé », mode sombre | **2,90** | 2,90 (non corrigé) |

Le bouton utilise le style `.bordered` + `.tint(accent)`, comme les boutons existants de l'app (« Générer une réponse IA », « Modèles de réponse »). Le problème est donc probablement **préexistant** et partagé ; la valeur mesurée est celle d'une approximation, le rendu réel de SwiftUI peut différer. Décision en attente (§7).

Débordement horizontal : 10 combinaisons (6 langues en clair à 100 %, allemand et français en sombre à 200 %, italien en sombre à 200 %, anglais niveau « à vérifier ») sans débordement. Point mineur : à 200 %, « Zusammenfassung » se coupe en milieu de mot dans le titre de la carte et dans le bouton allemand.

Erreur de méthode à éviter : une première version du banc d'essai faisait grossir **les marges** avec le texte, ce qui exagérait les problèmes. Dans SwiftUI, les marges sont en points fixes ; seules les polices suivent la taille de texte.

## 6. État exact du dépôt

- Dépôt : `siamubee2-max/AdminGuide`. Branche de développement imposée : `claude/us-senior-voice-assistant-q6eht5`.
- `main` contient la PR #17 (`1ba11e3`).
- La branche a été **recréée à partir de `main`** après la fusion de la #17 (fusion en squash). Un `--force-with-lease` ciblé sur l'ancien sommet a été nécessaire une fois ; c'était voulu, son contenu était déjà fusionné.
- PR #18 : https://github.com/siamubee2-max/AdminGuide/pull/18, brouillon, commits `c8c1502`, `bf3250d` et `a8fcc07` (plus un commit de correction de cette note), sans commentaire de revue, état `clean` sur `c8c1502`. La CI des commits suivants est à vérifier.
- Ce document et `docs/handoff/ui_check_insights.cjs` sont commités depuis `a8fcc07`, sur la même branche : la PR #18 contient donc aussi ces deux fichiers de documentation. Rien n'est en attente de commit.

## 7. Ce qui reste, par ordre recommandé

1. Vérifier la CI de la PR #18 sur `bf3250d`. Si elle est verte et que le propriétaire le demande : passer en « prête » et fusionner (squash, comme les PR précédentes).
2. **Contrôle sur appareil** : texte à 200 %, VoiceOver, mode sombre, mode « Contraste élevé » de l'app. Aucun substitut ne vaut le simulateur ou l'iPhone.
3. Décider du contraste du bouton `.bordered` + accent (voir §5.3) : le corriger partout ou seulement ici.
4. Évaluer le prompt sur 20 à 30 documents réels anonymisés, en français et en anglais, avec un relecteur humain (faux positifs d'arnaque = risque réel pour un senior). **Bloquant avant une mise en production.**
5. Migration de la table distante `documents` : ajouter les colonnes et le mapping dans `SupabaseRESTClient`. La migration doit être appliquée **avant** que le client n'envoie ces colonnes, sinon les enregistrements échouent. Ne pas le faire sans accord explicite.
6. Déployer la fonction Edge (`supabase/deploy.sh`) : **sur demande explicite du propriétaire uniquement**.
7. Locale `en-US` : aucune n'existe ; `en` est orientée Royaume-Uni (NHS, HMRC). Y mettre l'anglais simple niveau 6e à 8e grade, dates et montants US, et les documents US (Medicare Summary Notice, EOB, IRS notices). Ne pas modifier `en`.
8. Brancher le résumé pour un proche sur le partage familial existant (`FamilyStore`) plutôt que sur la feuille de partage : demande un consentement à cadrer.
9. Affichage : décider si « Zusammenfassung senden » mérite un libellé plus court en allemand.

## 8. Décisions produit en attente (ne pas trancher seul)

1. Cible prioritaire : senior autonome, couple, ou aidant comme acheteur ?
2. Famille : Supabase (existant : `FamilyView`, `FamilyStore`, `ShareDocumentView`) ou CloudKit (proposé par le dossier, **aucun code CloudKit n'existe**) ? CloudKit exige un iPhone et iCloud côté aidant.
3. Quota gratuit : le dossier dit 3 documents par mois, le code 2 (`consume_scan`, `UsageStore`). Prix du dossier en euros pour un marché américain.
4. Garder la règle « pas de lien ni de numéro généré par le modèle » ?
5. Données de santé : exclues de la version actuelle, ou traitées avec un avis juridique (HIPAA) ?
6. ASO : mots-clés FR du dossier = 102 caractères (limite 100, le dossier annonçait 99) ; sous-titres proposés = 43 et 35 caractères (limite 30). Proposition FR à 96 caractères dans `docs/SPEC-analyse-6-questions.md`. Les fichiers réellement envoyés à App Store Connect (`ios/AppStoreConnect/metadata/`) n'ont **pas** été modifiés.
7. Composio : non implémenté ; ses tarifs et son nombre d'intégrations n'ont pas été vérifiés. Toute action sortante (e-mail, agenda) devrait passer par une confirmation explicite avec aperçu.

## 9. Règles et pièges pour l'agent suivant

**Sécurité du produit**
- Ne jamais auto-payer. Ne jamais déclarer un document « arnaque » avec certitude : « signaux de risque ».
- Les codes d'action doivent rester **identiques** entre `analysisSchema.ts` et `DocumentAction.swift`.
- Le niveau de risque absent reste `nil`, jamais « aucun ».

**Git et GitHub**
- Travailler uniquement sur `claude/us-senior-voice-assistant-q6eht5`. Pousser avec `git push -u origin <branche>`.
- Si une PR de cette branche est fusionnée : repartir de `origin/main` sous le même nom, puis `--force-with-lease` ciblé sur l'ancien sommet (jamais de `--force` nu).
- Créer les PR **en brouillon**. Ne pas fusionner, ne pas passer en « prête » sans demande explicite du propriétaire.
- Accès GitHub : outils MCP (`mcp__github__*`). Pas de `gh`, sauf pour la recherche (`gh api -X GET search/code ...`). Dépôt limité à `siamubee2-max/AdminGuide`.
- Pas d'attente active de la CI : s'abonner à la PR (`subscribe_pr_activity`) et attendre l'événement.
- Ne jamais ignorer, désactiver ou mettre en quarantaine un test pour passer au vert.

**Messages de commit et de PR**
- Fin de commit : `Co-Authored-By: Claude <noreply@anthropic.com>` puis `Claude-Session: <lien de session>`. **Ne jamais inscrire d'identifiant de modèle** dans un commit ou une PR (consigne de l'environnement).
- Fin de description de PR : `🤖 Generated with [Claude Code](https://claude.com/claude-code)` puis le lien de session.

**Vie privée**
- Ne pas mettre d'informations personnelles du propriétaire (nom, e-mail) dans des requêtes à des services externes.

**Environnement**
- Aucune toolchain Swift : la **seule** compilation Swift est le job CI « iOS — build & tests unitaires » (environ 8 minutes). Une relecture d'équilibre d'accolades ne compile rien.
- Deno n'est pas préinstallé : `npm install -g deno@2`.
- Playwright et Chromium sont préinstallés : `require('playwright')` fonctionne depuis n'importe quel dossier ; ne pas le réinstaller.
- Fichiers temporaires dans le dossier scratchpad de la session, pas dans `/tmp` ni dans le dépôt.
- Documents longs pour le propriétaire : documents partagés (Claude Docs) plutôt que fichiers locaux.

**Ce qui est inventé ou à vérifier**
- Prix et fonctions des concurrents (MailShield, Verity, Savi, Callie Care…), chiffres AARP et Forbes, tarifs Composio : **non vérifiés**.
- Dans le bloc CloudKit du dossier : signature de `CKShareTransferRepresentation` et dépréciation éventuelle de `acceptSharesResultBlock` **non vérifiées**.

## 10. Commandes utiles

```bash
# Fonction Edge (depuis supabase/functions/ai)
deno check index.ts appAttest.ts
deno test --allow-env=SUPABASE_URL,SUPABASE_SERVICE_ROLE_KEY,APP_TEAM_ID,APP_BUNDLE_ID,APPLE_APP_ATTEST_ROOT_CA_PEM appAttest_test.ts analysisSchema_test.ts

# Parité des traductions (depuis la racine du dépôt)
python3 scripts/check-l10n-parity.py

# Contrôle visuel du bandeau (maquette HTML + Playwright)
node docs/handoff/ui_check_insights.cjs
# produit des PNG dans docs/handoff/shots/ et affiche contrastes et débordements
```

Le script `ui_check_insights.cjs` lit `L10n.swift` avec un chemin absolu (`/home/user/AdminGuide/...`) : l'adapter si le dépôt est ailleurs.

## 11. Liens

- PR #17 (fusionnée) : https://github.com/siamubee2-max/AdminGuide/pull/17
- PR #18 (brouillon) : https://github.com/siamubee2-max/AdminGuide/pull/18
- Cadrage : https://claude.ai/artifact/9inHUws38Ae5uSxDpPECTY
- Spec dans le dépôt : `docs/SPEC-analyse-6-questions.md`
