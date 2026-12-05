# Étiquette de confidentialité App Store (App Privacy)

À saisir dans App Store Connect → **Confidentialité de l’app**. Aligné sur le code iOS natif (`com.vibecode.monadminai.joqnph`) et `legal/privacy-policy.html`.

## Collecte de données

| Type de données | Collecté | Lié à l’identité | Suivi | Finalité |
|-----------------|----------|------------------|-------|----------|
| **Contenu utilisateur** (photos de courriers, texte OCR) | Oui | Non (device_id) | Non | Fonctionnalité de l’app |
| **Identifiants** (identifiant appareil / device_id) | Oui | Non | Non | Fonctionnalité, sync Supabase |
| **Achats** (historique abonnement via Apple/RevenueCat) | Oui | Oui (compte Apple) | Non | Fonctionnalité de l’app |
| **Données d’utilisation** (historique actions dans l’app) | Oui | Non | Non | Analytique produit / support |
| **Diagnostics** (crashes — si Sentry activé plus tard) | Optionnel | Non | Non | Stabilité |

## Non collecté (déclarer « Non »)

- Localisation précise / approximative (app iOS native **sans** GPS)
- Contacts, calendrier, santé HealthKit
- Données financières saisies par l’utilisateur (hors montants lus sur courriers scannés = contenu utilisateur)
- Publicité / suivi inter-apps : **NSPrivacyTracking = false**

## Données traitées côté serveur

- Analyse IA : envoi temporaire du contenu du document au backend (TLS).
- Supabase : métadonnées documents, réglages, famille (selon activation cloud).

## Privacy Manifest (Xcode)

Fichier `MonAdmin/PrivacyInfo.xcprivacy` inclus dans le target — APIs UserDefaults, raisons Apple requises.

## URL politique

https://inferencevision.store/confidentialite.html

**Important :** héberger `legal/` sur le domaine marketing avant soumission, ou utiliser une URL GitHub Pages temporaire validée par Apple.
