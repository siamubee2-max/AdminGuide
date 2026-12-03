# MonAdmin — iOS 26 natif (SwiftUI + Liquid Glass L99)

Application **SwiftUI** pour iOS **26+** : design L99 (accessibilité senior), **Liquid Glass**, intégration **Supabase REST**, **backend IA** (`/api/ai/*`), **linking aidant**, **B2B**, **RevenueCat** (SPM).

## Démarrage rapide

```bash
cd ios/MonAdmin
cp Config.xcconfig.example Config.xcconfig
# Éditer Config.xcconfig avec vos URLs/clés (voir backend/.env.example)
xcodegen generate            # régénère ADminGuide.xcodeproj depuis project.yml
open ADminGuide.xcodeproj
```

Dans Xcode : **Signing**, puis Run sur simulateur **iPhone 17** (iOS 26+).

> **Le projet Xcode est versionné.** `project.yml` est la source de vérité, mais
> `ADminGuide.xcodeproj/project.pbxproj` est committé : c'est ce fichier qu'ouvre
> un développeur après un clone, et c'est lui que compile la CI (sans relancer
> xcodegen). Après tout ajout/suppression de fichier Swift :
> `xcodegen generate` **puis committer le `.pbxproj`**. La CI échoue sinon
> (`scripts/check-xcode-sources.py`) — c'est exactement ce qui avait cassé
> `main` (DocumentAction.swift absent du projet, 4 erreurs de compilation).

## Configuration (`Config.xcconfig` ou Info.plist)

| Clé | Usage |
|-----|--------|
| `ADMIN_API_BASE_URL` | Backend Hono (`backend/`) — analyse IA, vocal, linking, B2B |
| `APP_API_KEY` | Header `X-App-Key` (optionnel) |
| `SUPABASE_URL` | `https://xxx.supabase.co` |
| `SUPABASE_ANON_KEY` | Clé anon Supabase |
| `REVENUECAT_API_KEY` | SDK public RevenueCat |

Sans backend : l'analyse IA utilise un **mock** local. Sans Supabase : cache **UserDefaults** + échantillons.

## Fonctionnalités portées (parcours Expo)

| Écran | Statut |
|-------|--------|
| Onboarding (choix / senior / aidant / code) | ✅ |
| Accueil, Scanner, Documents | ✅ |
| Résultat + génération de réponse IA | ✅ |
| Réglages (profil, langue, affichage, légal) | ✅ |
| Tableau de bord, Historique, Famille | ✅ |
| Premium (RevenueCat SPM + achats) | ✅ |
| Mode vocal (Speech continu + commandes) | ✅ |
| Confidentialité / CGU (HTML bundle) / FAQ | ✅ |
| Pro B2B, Confiance, FranceConnect, Communauté | ✅ |

## Architecture

```
MonAdmin/
  Design/           # L99Theme, L99GlassModifiers
  L10n/             # fr / en / es
  Models/
  Navigation/       # AppRouter, AppSheet
  Services/         # AIService, SupabaseRESTClient, Linking, B2B
  Stores/           # @Observable + @MainActor
  Views/
  Resources/Legal/  # privacy-policy.html, terms-of-use.html
```

## Design

`ios/design-system/MASTER.md` — tokens Liquid Glass et accessibilité.

## App Store Connect (distribution L99)

Métadonnées, abonnements, confidentialité, captures et checklist : **`ios/AppStoreConnect/README.md`**.

```bash
./ios/AppStoreConnect/scripts/print-metadata.sh fr-FR
```

## Build vérifié

```bash
xcodebuild -scheme MonAdmin -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.5' build
```
