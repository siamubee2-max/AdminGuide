# Spécification : analyse « 6 questions » et points associés

Statut au 19 novembre 2026. Branche `claude/us-senior-voice-assistant-q6eht5`.

Ce document dit ce qui est intégré au dépôt, ce qui reste à faire et les décisions à prendre. Il ne remplace pas la conception produit.

## 1. Les 6 questions et les champs correspondants

| # | Question | Champs | Origine | Statut |
|---|---|---|---|---|
| 1 | C'est quoi ? | `type`, `organisme`, `titre`, `categorie` | existant | Fait |
| 2 | C'est urgent ? | `urgence`, `urgenceLabel`, `dateLimite` | existant | Fait |
| 3 | C'est une arnaque ? | `niveauRisque`, `signauxRisque` | **nouveau** | Fait : serveur et bandeau iOS |
| 4 | Je dois faire quoi ? | `actions` (taxonomie), `action` (texte) | **nouveau** + existant | Fait : serveur, modèle et liste iOS |
| 5 | Comment ? | `action` (texte) + nom de l'organisme officiel | existant | Partiel : **pas de lien généré** (voir §3) |
| 6 | Qui peut m'aider ? | `resumeProche` | **nouveau** | Fait : serveur et carte iOS ; envoi par la feuille de partage du système |

Les champs nouveaux sont optionnels. Une analyse ancienne, ou une réponse du modèle incomplète, reste valide : `actions` est vide et `niveauRisque` vaut `null` (non évalué).

## 2. Taxonomie des actions

Les codes sont stables. Ils sont identiques dans toutes les langues et ne se traduisent pas.

| Code | Libellé FR (iOS) | Symbole SF |
|---|---|---|
| `payer` | Payer | `eurosign.circle.fill` |
| `envoyer` | Envoyer | `paperplane.fill` |
| `contester` | Contester | `exclamationmark.bubble.fill` |
| `appeler` | Appeler | `phone.fill` |
| `conserver` | Conserver | `archivebox.fill` |
| `prendre_rdv` | Prendre RDV | `calendar.badge.plus` |
| `fournir_justificatif` | Fournir un justificatif | `doc.text.fill` |
| `verifier_arnaque` | Vérifier si arnaque | `shield.lefthalf.filled` |
| `ignorer` | Ignorer | `xmark.circle` |

Source de vérité côté serveur : `supabase/functions/ai/analysisSchema.ts`. Côté iOS : `ios/MonAdmin/MonAdmin/Models/DocumentAction.swift`. Les deux listes doivent rester identiques.

## 3. Garde-fous

- **Ne pas auto-payer.** En risque `eleve`, `verifier_arnaque` passe toujours en premier, et `payer` reste après. La règle est dans `applySafetyRules` et couverte par les tests. Le prompt demande en plus de ne jamais pousser au paiement.
- **Signaux, pas verdicts.** Le prompt interdit de déclarer une arnaque avec certitude. Les champs parlent de `signauxRisque`.
- **Pas de lien, pas de numéro générés par le modèle.** Décision volontaire : un lien ou un numéro inventé est lui-même un vecteur d'arnaque. Le modèle nomme l'organisme officiel, et la personne le retrouve elle-même. La question 5 du cadrage (« lien officiel ») est donc couverte différemment.
- **Résumé pour un proche.** Le prompt exclut numéros de compte et détails médicaux. Le texte est tronqué à 400 caractères côté serveur.
- **Données.** Le chiffrement, la conformité CCPA/CPRA et RGPD ne sont pas traités par ce changement. À vérifier séparément.

## 4. Spécificités US : non fait

- **Il n'existe pas de locale `en-US`.** La locale `en` est orientée Royaume-Uni (NHS, HMRC, Council Tax dans les exemples). Il faut une locale distincte, côté `AppLanguage` iOS et côté `LANG_NAMES` / `COMMON_ORGANISMES` du serveur.
- **Anglais simple, niveau 6e à 8e grade.** À ajouter au prompt de la locale `en-US`. Ne pas l'ajouter à `en` : cela casserait le marché britannique.
- **Dates et montants US** (`$`, `MM/JJ/AAAA`) : à traiter dans la locale `en-US`.
- **Documents US** (Medicare Summary Notice, EOB, IRS notices) : à ajouter aux types et aux exemples d'organismes.
- **Espagnol.** La locale `es` existe, avec des exemples espagnols. L'espagnol US (`es-US`) reste à définir.

## 5. Accessibilité (axe 1)

- Un fichier `Design/AccessibilityModifiers.swift` existe déjà. Il n'a pas été audité ici.
- À vérifier sur appareil : texte dynamique jusqu'à 200 %, navigation VoiceOver et Voice Control, contraste sans reposer sur la seule couleur.
- Les « Accessibility Nutrition Labels » (iOS 26+) se déclarent dans App Store Connect. C'est une action manuelle, à faire après vérification des fonctions réelles.

## 6. ASO (App Store)

Les fichiers réellement envoyés à App Store Connect sont dans `ios/AppStoreConnect/metadata/`. Ils n'ont **pas** été modifiés : leur mise à jour est une décision de publication.

| Élément | Dossier | Fichier réel | Problème | Proposition |
|---|---|---|---|---|
| Sous-titre FR | « Scanner, comprendre et classer son courrier » (43 car.) ; « Votre assistant administratif vocal » (35) | « Scanner IA, démarches et santé » (30) | Limite de 30 caractères dépassée | Garder le fichier réel |
| Mots-clés FR | 102 caractères, annoncés à 99 | 100 caractères | Le dossier dépasse la limite | `aidant,administratif,parent,facture,autonomie,simplifier,protection,urgence,classeur,vocal,impôt` (96 car.) |
| Mots-clés US | liste de 83 caractères | liste différente | Les deux listes ne correspondent pas | À arbitrer ; le fichier en-US reste en place |

La proposition FR évite les mots déjà présents dans le nom et le sous-titre (`courrier`, `senior`, `scanner`, `démarches`, `santé`), qui sont sans effet dans ce champ.

Le fichier `aso/app-store-metadata.md` mentionne aussi « MonAdmin » dans son titre : à harmoniser avec « AdminGuide ».

## 7. Mode Famille et partage

- Il existe déjà : `FamilyView`, `FamilyStore`, `ShareDocumentView`, branchés sur Supabase.
- Le dossier décrit une version CloudKit (`CKShare`, zones personnalisées). **Aucun code CloudKit n'existe dans le dépôt.**
- **Décision à prendre :** rester sur Supabase, ou migrer vers CloudKit. CloudKit impose que l'aidant ait un iPhone et un compte iCloud, ce qui exclut les aidants Android et ceux sans iCloud. Recommandation : rester sur Supabase tant qu'il n'y a pas de raison forte de migrer.
- L'alerte « document urgent non traité » n'est pas implémentée. Elle demande une règle serveur, des notifications, et un consentement visible du senior. Elle ne doit pas devenir une surveillance à son insu.

## 8. Modèle économique : décision, non modifié

| Point | Dossier | Code existant |
|---|---|---|
| Gratuit | 3 documents par mois | 2 scans par mois, fonction `consume_scan` (commentaire de `index.ts`) |
| Abonnement famille | 5,99 à 7,99 €/mois | Entitlements `premium_entitlements` ; prix à confirmer |

Le dossier mélange des euros et un marché américain. À trancher avant toute modification du code de quota ou de paywall.

## 9. Composio : non implémenté

- Les actions proposées (rappels dans l'agenda, envoi d'e-mails de contestation) agissent sur les comptes du senior. Chaque action sortante doit passer par une confirmation explicite avec aperçu. Aucun envoi automatique.
- Les tarifs et le nombre d'applications cités n'ont pas été vérifiés. Ils doivent l'être sur les pages officielles avant tout usage.
- Recommandation : phase 2, une fois les 6 questions validées avec de vrais utilisateurs.

## 10. Vérifications effectuées

> **Mise à jour du 03/12/2026** — les trois lignes « non fait » ci-dessous ont été
> traitées lors de l'audit du 03/12 : le projet Xcode a été régénéré
> (`DocumentAction.swift` manquait au `.pbxproj`, ce qui cassait la compilation
> depuis un clone frais) et les tests unitaires iOS tournent (44/44).

| Contrôle | Résultat |
|---|---|
| `deno check index.ts appAttest.ts` (CI) | OK |
| `deno test` sur `appAttest_test.ts` et `analysisSchema_test.ts` | 17 tests réussis |
| Compilation Swift (Xcode) | **OK** (03/12/2026) — `xcodebuild test`, simulateur iPhone 17 Pro |
| Tests unitaires iOS (`MonAdminUnitTests`) | **44 tests réussis**, 0 échec (03/12/2026) |
| Qualité du prompt sur de vrais documents | **Non évaluée** : aucune clé API ici |

## 11. Prochaines étapes

1. Compiler dans Xcode et lancer `LogicTests`.
2. **Fait** : affichage dans l'écran de résultat et dans la fiche d'un document (`Views/Shared/AnalysisInsightViews.swift`). Bandeau de risque (icône et texte, pas seulement de la couleur), liste des actions, carte « Résumé pour un proche ». Libellés dans les six langues, parité vérifiée.
   **Limite connue** : la table distante `documents` ne porte pas les nouveaux champs. En attendant une migration (colonnes + mapping dans `SupabaseRESTClient`), `DocumentStore.mergingLocalInsights` les reprend du cache local par titre, organisme et date d'ajout. Un document ouvert sur un autre appareil, ou après réinstallation, n'aura pas ces champs. La migration doit être appliquée avant que le client n'envoie ces colonnes : sinon les enregistrements échouent.
   **Reste à décider** : brancher le résumé sur le partage familial existant (`FamilyStore`) plutôt que sur la feuille de partage du système.
3. Évaluer le prompt sur 20 à 30 documents réels anonymisés, en français et en anglais, avec un relecteur humain.
4. Créer la locale `en-US` (§4).
5. Trancher les décisions ci-dessous.

## 12. Décisions à prendre

1. Cible prioritaire : senior autonome, couple, ou aidant comme acheteur ?
2. Famille : Supabase (existant) ou CloudKit ?
3. Quota gratuit et prix : 2 ou 3 documents par mois ; prix en euros ou en dollars selon le marché.
4. Liens officiels : maintenir la règle « pas de lien généré » ?
5. Données de santé : exclues de la version actuelle, ou traitées avec un avis juridique (HIPAA) ?
6. Mots-clés ASO : publier la proposition FR et arbitrer la liste US.

## 13. Points relevés, hors périmètre

- `.github/copilot-instructions.md` décrit une application Expo dans `mobile/`, qui n'existe plus dans le dépôt. La documentation est à mettre à jour.
