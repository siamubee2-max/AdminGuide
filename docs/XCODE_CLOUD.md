# Build cloud avec le SDK iOS 27 (Mac Intel)

## Pourquoi

App Store Connect exige un binaire compilé avec le **SDK iOS 27**. Xcode 27 ne
fonctionne pas sur Mac Intel, et le Xcode 26.5 installé ici ne produit que du
SDK 26. Le build doit donc se faire **dans le cloud**, avec Xcode 27.

Bonne nouvelle : **il n'est pas nécessaire d'avoir Xcode 27 en local**. Xcode
Cloud exécute la version d'Xcode choisie dans le workflow, quelle que soit celle
de la machine qui a configuré le projet. Xcode 26.5 suffit pour l'installation
initiale (une fois).

## Ce qui est déjà prêt dans le dépôt

| Élément | Rôle |
|---|---|
| `ios/MonAdmin/project.yml` → `configFiles` | Le projet référence `Config.xcconfig`, donc les clés de `Info.plist` ne sont plus vides |
| `ios/MonAdmin/ci_scripts/ci_post_clone.sh` | Écrit `Config.xcconfig` depuis les variables d'environnement du workflow, et **échoue** si une variable manque |
| `Config.xcconfig` (gitignoré) | Contient les URLs/clés ; jamais committé |
| `ADminGuide.xcodeproj` | Régénéré avec XcodeGen 2.49 et committé ; CI vérifie qu'aucune source ne manque |

## Installation initiale (une seule fois, ~5 min)

1. Ouvrir `ios/MonAdmin/ADminGuide.xcodeproj` dans **Xcode 26.5**.
2. Menu **Xcode → Settings → Accounts** : vérifier que l'Apple ID du compte
   développeur (`SPLML3CN76`) est connecté.
3. Onglet **Report navigator → Cloud** (icône nuage, à droite), puis
   **Get Started with Xcode Cloud**.
4. Choisir le produit `com.vibecode.monadminai.joqnph`, autoriser l'accès au dépôt
   GitHub `siamubee2-max/AdminGuide`.
5. Xcode crée le produit et propose un premier workflow : accepter, puis
   l'éditer (bouton **Edit Workflow**).

> Les workflows sont modifiables ensuite dans **App Store Connect → Xcode
> Cloud**, mais la création initiale du *produit* passe obligatoirement par
> Xcode. C'est la seule étape non automatisable.

## Réglages du workflow

| Réglage | Valeur |
|---|---|
| **Environment → Xcode** | **Xcode 27** (c'est le point clé ; macOS latest) |
| Scheme | `MonAdmin` |
| Configuration | `Release` |
| Start condition | Branch changes → `main` (ou manuel) |
| **Environment → Environment Variables** | voir tableau ci-dessous |
| Post-action | **TestFlight (Internal Testing)** |
| Build number | laisser Xcode Cloud le gérer (`CI_BUILD_NUMBER`) |

### Variables d'environnement à créer

| Nom | Valeur |
|---|---|
| `SUPABASE_URL` | `https://xoabtsjflcbmurmmaezx.supabase.co` |
| `SUPABASE_ANON_KEY` | clé anon du projet Supabase |
| `ADMIN_API_BASE_URL` | URL du backend Bun (facultative : sans elle, liaison aidant et contact B2B sont indisponibles) |
| `AI_API_BASE_URL` | `https://xoabtsjflcbmurmmaezx.supabase.co/functions/v1` |
| `APP_API_KEY` | la clé partagée attendue par la fonction Edge `ai` |
| `REVENUECAT_API_KEY` | clé SDK publique `appl_…` (optionnelle) |

Ce sont des valeurs d'application : `SUPABASE_ANON_KEY` et `APP_API_KEY` finissent
de toute façon dans l'IPA. **Ne jamais** mettre ici `SUPABASE_SERVICE_ROLE_KEY`,
`ANTHROPIC_API_KEY` ou `OPENAI_API_KEY` — elles vivent côté Edge Function.

## Piège xcconfig (déjà corrigé, à connaître)

Dans un `.xcconfig`, `//` ouvre un commentaire. Écrire
`SUPABASE_URL = https://x.supabase.co` donne la valeur **`https:`** — l'app
démarre alors sans backend et retombe sur le mock, sans aucune erreur de build.
D'où l'écriture `https:/$()/x.supabase.co` (le `$()` insère une chaîne vide
entre les deux barres). Vérifié sur une archive Release : les valeurs
retrouvées dans `Info.plist` sont bien complètes.

## Vérifier que le build est bon

Le script `ci_post_clone.sh` refuse de continuer si une variable manque : un
build rouge vaut mieux qu'une app TestFlight qui ne parle à aucun serveur.

Après le premier build réussi :

1. App Store Connect → TestFlight : le build apparaît avec la version d'Xcode
   utilisée (doit indiquer **Xcode 27** / SDK 27).
2. Installer sur un appareil, ouvrir un scan : si l'analyse répond, les clés
   sont bonnes ; si l'app affiche le mock, c'est que `Config.xcconfig` n'a pas
   été généré (vérifier les variables du workflow).
3. `APP_ATTEST_ENVIRONMENT` vaut `production` en Release (entitlements) : les
   attestations App Attest partent sur l'environnement de production.

## Dépannage

| Symptôme | Cause probable |
|---|---|
| `xcodebuild: error: Could not resolve package dependencies` | Premier build : Xcode Cloud résout RevenueCat, relancer |
| `error: variable Xcode Cloud manquante : APP_API_KEY` | Variable absente du workflow |
| App en mode mock | `Config.xcconfig` non généré, ou valeurs vides |
| `Invalid SDK` à l'envoi | Le workflow utilise encore Xcode 26 : le passer à 27 |
| Signature échoue | Compte Apple ID non connecté dans Xcode, ou App ID sans la capability App Attest |

## Alternative si Xcode Cloud est indisponible

Un runner GitHub `macos-latest` peut aussi compiler avec un Xcode récent, mais
il faudrait alors gérer soi-même certificats de distribution et profils
(signature), ce que Xcode Cloud fait automatiquement. À réserver au cas où le
produit Xcode Cloud ne pourrait pas être créé.
