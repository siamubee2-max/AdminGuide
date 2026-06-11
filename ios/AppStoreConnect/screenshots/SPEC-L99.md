# Captures d’écran App Store — charte L99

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

## Style visuel L99

- Fond : `#ECFEFF` (clair) ou capture en mode sombre `#0F172A`.
- Accent primaire : `#0891B2`, succès `#059669`.
- Typo : titres SF Rounded Bold, corps ≥ 16 pt visible sur capture.
- Montrer **Liquid Glass** sur une carte (pas toute la liste en verre).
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
- Motif suggéré : pictogramme courrier + bouclier, palette L99 cyan/vert.
