# Passation AdminGuide : analyse « 6 questions », affichage iOS et état du travail

Document de reprise pour un autre agent (harness DeepSeek ou autre). Il dit ce qui a été fait, comment c'est vérifié, ce qui reste, et les pièges. État au **19 novembre 2026**, mis à jour le **10 décembre 2026** (voir §4.4 et §6 pour ce qui a changé depuis).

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

### 4.2 iOS (PR #18, **fusionnée** dans `main` le 3 décembre 2026)

- Affichage dans l'écran de résultat et dans la fiche d'un document :
  - `RiskBanner` : icône + titre + conseil + signaux + pied. Masqué si le niveau est `aucun` ou `nil`.
  - `ActionsCard` : actions, la première en gras.
  - `FamilySummaryCard` : résumé + `ShareLink` (feuille de partage du système, la personne choisit le destinataire).
- 17 clés de traduction dans les 6 langues (`risk.*`, `result.actions_title`, `result.family_summary_*`, `action.*`). Total : 237 clés × 6 langues.
- **Persistance** : les champs sont copiés à l'enregistrement (`addFromAnalysis`). La table distante `documents` ne les porte pas, et `load()` ainsi que `reloadAfterRemoteSave()` remplaçaient les documents locaux par les versions serveur. `DocumentStore.mergingLocalInsights` reprend les champs du cache local par clé `titre|organisme|dateAjout`. C'est un palliatif, à retirer quand le schéma distant les stockera.
- 7 tests XCTest ajoutés (décodage tolérant, niveau inconnu, libellés, 3 tests de fusion).

### 4.3 Correction de contraste (commit `bf3250d`, devenu `117db31` à la fusion)

Voir §5.3. Titre et pied du bandeau passent en couleur de texte principale ; seule l'icône garde la teinte.

### 4.4 Travail ajouté par d'autres auteurs dans la PR #18 et sur `main`

Après le dernier push de l'auteur de ce document, la PR #18 a reçu des commits d'un autre agent (auteur « AdminGuide Agent ») et un commit de Christophe Weber. Ils sont listés **d'après leurs titres et le message du commit de la base de données ; le code n'en a pas été relu en détail**.

| Commit | Titre | Ce que ça change par rapport aux points ouverts de ce document |
|---|---|---|
| `0f86c2c` | fix(a11y): contraste WCAG AA des boutons `.bordered` et du badge d'urgence | Traite le contraste du bouton « Envoyer ce résumé » (§5.3) |
| `fa9d74f` | feat(db): colonnes des insights « 6 questions » sur la table `documents` | Ajoute `supabase/migrations/20261119_documents_insights.sql`, met à jour `backend/db/schema.sql` et mappe les 4 champs dans `DocumentRow` (`SupabaseRESTClient.swift`). **Le message du commit dit que la migration n'a pas été appliquée** (aucun jeton Supabase dans l'environnement de cet agent). |
| `a112fb1` | fix(l10n): libellé allemand du bouton de partage raccourci | Traite le point sur « Zusammenfassung senden » |
| `599fc0e` | chore(build): projet Xcode régénéré, banc d'essai portable | Hors périmètre |
| `e86f748` | test(ui): vérification visuelle du badge et des boutons sur le rendu réel | À relire : peut remplacer le banc d'essai HTML de §5.3 |
| `9c12ad5` | fix(security): verrouille les tables `social_autopilot`, borne l'Edge IA, jetons iOS en Keychain | Hors périmètre, touche aussi la fonction Edge `ai` |

Depuis la fusion de la PR #18, `main` a reçu 15 commits, de `b2ac5ec` à `0679b73` (liste complète : `git log --oneline 9c12ad5..0679b73`). Les principaux, d'après leurs titres :

- Sécurité : `b2ac5ec` (8 corrections de l'audit du 3 décembre, dont des changements dans la fonction Edge `ai`), `59fd55c` et `b802027` (durcissement RLS, `SECURITY DEFINER` et Storage).
- Migrations ajoutées après celle des insights, **dont l'application en production est à vérifier aussi** : `20261127_social_autopilot_lockdown.sql`, `20261203_linking_codes.sql` et les quatre `20261204_*.sql`.
- Sortie iOS : `8314494` (préparation de la version 1.0.1), `78370a2` (RevenueCat pour Xcode 27), `727a166` (signature), `0679b73` (icônes et orientations iPad). Un build client est donc en préparation : le point 1 du §7 est d'autant plus prioritaire.

## 5. Vérifications

### 5.1 Ce qui a tourné

| Contrôle | Résultat |
|---|---|
| `deno check index.ts appAttest.ts` (local et CI) | OK |
| `deno test` (App Attest + analyse), local | 17 tests réussis |
| `python3 scripts/check-l10n-parity.py` | OK, 237 clés × 6 langues |
| CI de la PR #17 | 4 jobs verts |
| CI de la PR #18 sur `c8c1502` et sur `a42a3a8` | 4 jobs verts chacun, dont « iOS — build & tests unitaires » (compilation Swift réussie) |
| CI de la PR #18 sur `1d91508` et `9c12ad5` (sommets ajoutés par d'autres auteurs) | Événements GitHub « suite de contrôles terminée » **sans échec signalé** ; les résultats par job n'ont pas été relus |

### 5.2 Ce qui n'a PAS été fait

- Aucun test sur **appareil réel** : le propriétaire a proposé son iPhone branché, mais aucun ordinateur n'était connecté à la session (`list_computer_folders` renvoyait vide).
- Aucun rendu SwiftUI réel (simulateur) : Dynamic Type, VoiceOver, mode sombre sont **non vérifiés sur la vraie app**.
- **Qualité du prompt sur de vrais documents : non évaluée** (aucune clé API dans l'environnement).
- **État de la production : inconnu.** L'auteur de ce document n'a jamais lancé `supabase/deploy.sh`, et une tentative de lecture seule le 10 décembre a été **refusée** : l'API de gestion Supabase (jeton injecté par le proxy) et le connecteur Supabase répondent « pas les droits » (lecture des colonnes, des migrations et des fonctions). On ne sait donc pas si la migration `20261119_documents_insights.sql` est appliquée, ni si la fonction `ai` déployée porte le nouveau prompt. Ne pas contourner ce refus ; faire vérifier par quelqu'un qui a l'accès (requête en §10).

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

Le bouton utilise le style `.bordered` + `.tint(accent)`, comme les boutons existants de l'app (« Générer une réponse IA », « Modèles de réponse »). Le problème est donc probablement **préexistant** et partagé ; la valeur mesurée est celle d'une approximation, le rendu réel de SwiftUI peut différer. Le commit `0f86c2c` (§4.4) vise ce contraste ; son effet réel est à vérifier, la mesure ci-dessus date d'avant.

Débordement horizontal : 10 combinaisons (6 langues en clair à 100 %, allemand et français en sombre à 200 %, italien en sombre à 200 %, anglais niveau « à vérifier ») sans débordement. Point mineur : à 200 %, « Zusammenfassung » se coupe en milieu de mot dans le titre de la carte et dans le bouton allemand.

Erreur de méthode à éviter : une première version du banc d'essai faisait grossir **les marges** avec le texte, ce qui exagérait les problèmes. Dans SwiftUI, les marges sont en points fixes ; seules les polices suivent la taille de texte.

## 6. État exact du dépôt

- Dépôt : `siamubee2-max/AdminGuide`. Branche de développement imposée : `claude/us-senior-voice-assistant-q6eht5`.
- PR #17 : **fusionnée** en squash dans `main` (`1ba11e3` à la fusion, `9bd239a` dans l'historique actuel de `main`).
- PR #18 : **fusionnée le 3 décembre 2026** par le propriétaire du dépôt, 10 commits, fusion qui a **réécrit les identifiants** (rebase) : les commits de l'auteur de ce document `c8c1502`, `bf3250d`, `a8fcc07`, `a42a3a8` sont devenus `83db244`, `117db31`, `8afda29`, `363dc57`. Ce document et `docs/handoff/ui_check_insights.cjs` sont dans `main`.
- Au 10 décembre 2026, le sommet de `main` est `0679b73`. Aucune PR n'est ouverte par l'auteur de ce document.
- La branche de développement imposée, `claude/us-senior-voice-assistant-q6eht5`, est **recréée à partir de `main`** après chaque fusion ; un `--force-with-lease` ciblé sur l'ancien sommet est alors nécessaire pour pousser (jamais un `--force` nu).

## 7. Ce qui reste, par ordre recommandé

1. **Avant toute sortie d'un build client : confirmer que la migration `20261119_documents_insights.sql` est appliquée en production.** Le client envoie désormais les 4 colonnes (`DocumentRow`) ; PostgREST rejette les colonnes inconnues, donc l'enregistrement échouerait pour tout document qui porte des insights (un document sans insights omet ces clés et s'enregistre normalement). Requête de contrôle en §10. L'appliquer ou déployer la fonction Edge (`supabase/deploy.sh`) : **sur demande explicite du propriétaire uniquement**.
2. Confirmer que la fonction `ai` déployée porte bien le nouveau prompt (sinon un scan ne renvoie pas les champs). Même précaution.
3. **Contrôle sur appareil** : texte à 200 %, VoiceOver, mode sombre, mode « Contraste élevé » de l'app. Relire d'abord `e86f748` (test visuel sur le rendu réel) : il couvre peut-être déjà une partie.
4. Évaluer le prompt sur 20 à 30 documents réels anonymisés, en français et en anglais, avec un relecteur humain (faux positifs d'arnaque = risque réel pour un senior). **Bloquant avant une mise en production.**
5. Retirer le palliatif `DocumentStore.mergingLocalInsights` seulement une fois la migration vérifiée en production : il reste utile tant que des documents anciens n'ont pas ces colonnes côté serveur.
6. Locale `en-US` : aucune n'existe ; `en` est orientée Royaume-Uni (NHS, HMRC). Y mettre l'anglais simple niveau 6e à 8e grade, dates et montants US, et les documents US (Medicare Summary Notice, EOB, IRS notices). Ne pas modifier `en`.
7. Brancher le résumé pour un proche sur le partage familial existant (`FamilyStore`) plutôt que sur la feuille de partage : demande un consentement à cadrer.
8. Mettre à jour `docs/SPEC-analyse-6-questions.md` : sa section « Limite connue » (§11, point 2) décrit encore la table distante comme sans colonnes, ce qui n'est plus vrai dans le code (reste vrai en production tant que la migration n'est pas confirmée).

Points de l'ancienne liste **traités par d'autres commits** (§4.4) : contraste du bouton `.bordered`, libellé allemand du bouton de partage, migration et mapping de la table `documents`.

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
- Accès GitHub : **les outils `mcp__github__*` ont été retirés** (consigne de l'environnement du 3 décembre). Utiliser `gh api` en REST : la CI par `gh api repos/siamubee2-max/AdminGuide/commits/<sha>/check-runs`, les PR par `gh api repos/.../pulls/<n>`. Les commandes « porcelaine » (`gh pr`, `gh issue`, `gh repo view`, `gh search`) passent par GraphQL et sont refusées. Seuls `subscribe_pr_activity` et `unsubscribe_pr_activity` restent disponibles pour suivre une PR. Dépôt limité à `siamubee2-max/AdminGuide`.
- Accès Supabase : le jeton injecté par le proxy et le connecteur Supabase **n'ont pas les droits de lecture** sur la base, les migrations et les fonctions (refusé le 10 décembre). Ne pas chercher à le contourner ; demander une vérification à quelqu'un qui a l'accès.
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

# Vérifier en production que la migration des insights est appliquée
# (à exécuter dans l'éditeur SQL Supabase du projet xoabtsjflcbmurmmaezx, lecture seule) :
#   select column_name, data_type
#   from information_schema.columns
#   where table_schema = 'public' and table_name = 'documents'
#     and column_name in ('actions', 'risk_signals', 'scam_risk', 'family_summary');
# Attendu : 4 lignes. Moins : la migration n'est pas appliquée, ne pas sortir de build client.
# Fonction Edge déployée : `supabase functions list --project-ref xoabtsjflcbmurmmaezx`
# (compare la date de mise à jour de `ai` avec les commits qui touchent supabase/functions/ai/).

# Contrôle visuel du bandeau (maquette HTML + Playwright)
node docs/handoff/ui_check_insights.cjs
# produit des PNG dans docs/handoff/shots/ et affiche contrastes et débordements
```

Le script `ui_check_insights.cjs` lit `L10n.swift` avec un chemin absolu (`/home/user/AdminGuide/...`) : l'adapter si le dépôt est ailleurs.

## 11. Liens

- PR #17 (fusionnée) : https://github.com/siamubee2-max/AdminGuide/pull/17
- PR #18 (fusionnée le 3 décembre 2026) : https://github.com/siamubee2-max/AdminGuide/pull/18
- Cadrage : https://claude.ai/artifact/9inHUws38Ae5uSxDpPECTY
- Spec dans le dépôt : `docs/SPEC-analyse-6-questions.md`
