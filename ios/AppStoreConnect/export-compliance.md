# Conformité export (chiffrement)

## App Store Connect

Lors de la soumission du build, répondre :

- **Votre app utilise-t-elle le chiffrement ?** → Oui (HTTPS uniquement)
- **Est-elle exemptée ?** → Oui — catégorie standard (TLS pour API Supabase, backend IA, RevenueCat)

## Xcode / Info.plist

`ITSAppUsesNonExemptEncryption` = **false** (défini dans `project.yml`).

Aucune déclaration CCATS annuelle requise pour du TLS standard uniquement.
