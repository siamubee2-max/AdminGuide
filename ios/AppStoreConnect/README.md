# App Store Connect — AdminGuide L99 (iOS 26)

Dossier prêt à copier-coller dans [App Store Connect](https://appstoreconnect.apple.com) pour l’app native **`com.adminguide.monadmin`**.

## Identité app

| Champ | Valeur |
|-------|--------|
| Nom | AdminGuide |
| Bundle ID | `com.adminguide.monadmin` |
| SKU | `monadmin-l99-ios` |
| Langue principale | Français (France) |
| Catégorie primaire | Productivité |
| Catégorie secondaire | Style de vie |
| Âge | 4+ (voir `age-rating/questionnaire.md`) |
| iOS minimum | 26.0 |

## Où coller quoi (interface Apple)

### 1. App Information
- **Nom** : `metadata/fr-FR/name.txt`
- **Sous-titre** (30 car.) : `metadata/fr-FR/subtitle.txt`
- **Catégories** : Productivité + Style de vie
- **URL assistance** : `metadata/fr-FR/support_url.txt`
- **URL marketing** : `metadata/fr-FR/marketing_url.txt`
- **Droits sur le contenu** : ne contient pas de contenu tiers (sauf IA générative déclarée en review)

### 2. Version 1.0.0 → Français
- **Texte promotionnel** : `metadata/fr-FR/promotional_text.txt`
- **Description** : `metadata/fr-FR/description.txt`
- **Mots-clés** : `metadata/fr-FR/keywords.txt`
- **URL confidentialité** : `metadata/fr-FR/privacy_policy_url.txt`
- **Nouveautés** : `metadata/fr-FR/release_notes.txt`

Répéter la localisation **anglais (États-Unis)** avec les fichiers `metadata/en-US/*`.

### 3. Abonnements (Achats intégrés)
Créer le groupe **AdminGuide Premium**, puis 4 abonnements auto-renouvelables :

| Product ID | RevenueCat package |
|------------|-------------------|
| `com.adminguide.monadmin.essential.monthly` | `$rc_monthly` |
| `com.adminguide.monadmin.essential.annual` | `$rc_annual` |
| `com.adminguide.monadmin.family.monthly` | `$rc_family_monthly` |
| `com.adminguide.monadmin.family.annual` | `$rc_family_annual` |

Libellés : `subscriptions/localizations/fr-FR.json` et `en-US.json`.  
Prix indicatifs : `subscriptions/products.json` (à ajuster par territoire dans ASC).

**RevenueCat** : lier chaque Product ID App Store à l’entitlement `premium` ou `family`.

### 4. Confidentialité de l’app
Suivre `app-privacy/nutrition-labels.md` champ par champ.

### 5. Classification / âge
Réponses : `age-rating/questionnaire.md`.

### 6. Soumission pour examen
- **Notes** : `review/notes.txt`
- **Contact** : `review/contact.json`
- **Chiffrement** : app utilise uniquement HTTPS standard → **Non**, exempt (voir `export-compliance.md` et `ITSAppUsesNonExemptEncryption` dans le projet Xcode).

### 7. Captures & icône
- Spécifications L99 : `screenshots/SPEC-L99.md`
- Icône 1024×1024 dans `Assets.xcassets/AppIcon.appiconset/`

## Hébergement légal (obligatoire avant review)

Publier sur le web (ex. `https://inferencevision.store`) :

```
/legal/privacy-policy.html  ← legal/privacy-policy.html
/legal/terms-of-use.html    ← legal/terms-of-use.html
/support                    ← page contact (email contact@inferencevision.store)
```

Sans site live, Apple peut rejeter les URLs de confidentialité.

## Navigateur (Playwright) — captures & assistant

### Captures L99 (iPhone + iPad)

| Dossier | Taille | À uploader dans ASC |
|---------|--------|---------------------|
| `screenshots/fr-FR/iphone-6.7/` | 1290×2796 | iPhone 6,7″ |
| `screenshots/fr-FR/iphone-6.9/` | 1320×2868 | iPhone 6,9″ |
| `screenshots/fr-FR/ipad-13/` | 2064×2752 | iPad 13″ |

Fichiers communs : `01-accueil` … `05-vocal` (accueil, scanner, résultat, documents, vocal).

Regénérer :

```bash
cd ios/AppStoreConnect/screenshots/preview
python3 -m http.server 8765 --bind 127.0.0.1
# Puis Playwright (Cursor) ou : ./scripts/capture-with-browser.sh
```

### Assistant local (copier-coller ASC)

```bash
cd ios/AppStoreConnect
python3 -m http.server 8770 --bind 127.0.0.1
open http://127.0.0.1:8770/asc-assistant.html
```

Page avec tous les champs métadonnées + aperçu des captures + lien **App Store Connect**.

### Pages légales (test local avant mise en ligne)

```bash
cd legal && python3 -m http.server 8766 --bind 127.0.0.1
```

Vérifier : http://127.0.0.1:8766/privacy-policy.html et support.html

## Script d’aperçu

```bash
./ios/AppStoreConnect/scripts/print-metadata.sh fr-FR
```

## CLI `asc` (optionnel)

```bash
brew install asc
asc auth login
# Après création de l’app dans ASC :
asc metadata push --app "<APP_ID>" --version "1.0.0" --dir ios/AppStoreConnect/metadata
```

(Adapter la structure si votre version d’`asc` attend le format canonical `app-info/` + `version/` — sinon copier-coller manuellement depuis les `.txt`.)

## Checklist avant « Soumettre »

- [ ] App créée avec bundle `com.adminguide.monadmin`
- [ ] Build iOS 26 uploadé (Archive Xcode → Distribute)
- [ ] Icône 1024 + captures 6.7" / 6.9"
- [ ] Métadonnées fr-FR + en-US
- [ ] 4 IAP créés + groupe d’abonnement + capture paywall pour review
- [ ] RevenueCat : offerings + entitlements alignés
- [ ] URLs privacy / support accessibles en HTTPS
- [ ] Privacy Nutrition Labels + `PrivacyInfo.xcprivacy` dans le binaire
- [ ] Export compliance : pas de chiffrement non exempt
- [ ] Notes reviewer + contact renseignés
