# Captures d’écran App Store — charte Ink (ex-L99)

> **Mise à jour 2026-08** : l'app livrée utilise le design system **Ink**
> (voir `ios/design-system/MASTER.md`). Les captures doivent montrer l'app
> réelle — palette Ink ci-dessous, pas l'ancienne charte cyan L99.

## Tailles obligatoires (iPhone)

| Appareil | Résolution | Usage |
|----------|------------|--------|
| iPhone 6.9" (16 Pro Max) | 1320 × 2868 | Obligatoire si iOS 26 cible grand écran |
| iPhone 6.7" | 1290 × 2796 | Alternative acceptée |
| iPhone 6.5" | 1284 × 2778 | Legacy |

iPad 13" (2064 × 2752) si `TARGETED_DEVICE_FAMILY` inclut iPad — **oui** dans `project.yml`.

## 5 écrans recommandés (storytelling senior)

1. **Accueil** — salutation, carte « Scanner », accès rapide, badge urgence.
2. **Scanner** — cadre document + bouton photo large (≥ 72 pt).
3. **Résultat** — urgence couleur, explication simple, action recommandée.
4. **Documents** — liste avec pastilles vert/orange/rouge.
5. **Mode vocal** — micro central, interface épurée.

Option 6 : **Réglages** — taille texte / contraste (accessibilité).

## Style visuel Ink

- Fond : `#FAFAF9` (papier clair) ou capture en mode sombre `#0E0E10`.
- Encre : `#18181B` ; accent : `#2D5BFF` ; urgences vert `#059669` /
  orange `#D97706` / rouge `#DC2626`.
- Typo : titres SF Rounded Bold, corps ≥ 16 pt visible sur capture.
- Cartes blanches à bordure hairline, CTA plein encre (« bouton noir »).
- Pas de texte marketing incrusté par Apple — utiliser sous-titres App Store à la place.
- Langue des captures : **fr-FR** en priorité ; jeu **en-US** optionnel.

## Dossiers générés (fr-FR)

| Dossier | Résolution | Appareil ASC |
|---------|------------|----------------|
| `fr-FR/iphone-6.7/` | 1290 × 2796 | iPhone 6,7" |
| `fr-FR/iphone-6.9/` | 1320 × 2868 | iPhone 6,9" |
| `fr-FR/ipad-13/` | 2064 × 2752 | iPad 13" |

## Génération (navigateur / Playwright)

```bash
cd ios/AppStoreConnect/screenshots/preview
python3 -m http.server 8765 --bind 127.0.0.1
# Playwright MCP ou node capture-all.mjs (après npm install playwright)
```

Maquettes iPad : `preview/ipad/*.html` (grille large L99).

## Icône App Store

- **1024×1024** PNG, pas de transparence, pas de coins arrondis (Apple arrondit).
- Placer dans `ios/MonAdmin/MonAdmin/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`.
- Motif suggéré : pictogramme courrier + bouclier, palette Ink (encre #18181B, accent #2D5BFF).
