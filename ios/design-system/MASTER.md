# MonAdmin — Design System « Ink » (charte officielle)

> **Note de décision (2026-08)** : l'application est entièrement construite sur le
> système **Ink** (`Design/InkTheme.swift`). L'ancienne charte « L99 »
> (cyan/vert + Liquid Glass) n'a jamais été appliquée aux vues livrées ; ses
> tokens subsistent dans `Design/L99Theme.swift` uniquement pour les helpers
> typographiques (`appFont`, `Color(hex:)`) et ne doivent plus guider de
> nouveaux écrans. Les captures App Store doivent refléter Ink.

## Identité
- **Produit** : Assistant administratif IA pour seniors (MonAdmin / AdminGuide)
- **Plateforme** : SwiftUI natif, iOS 26+
- **Style** : « Ink » — encre quasi-noire sur papier blanc cassé chaud, un seul
  accent réservé à ce qui compte. Premium, international, sans connotation
  nationale ni « tech-pastel ». Accessible & Ethical — contrastes élevés,
  cibles tactiles larges.

## Couleurs (InkTheme)
| Token | Light | Dark | Usage |
|-------|-------|------|-------|
| `ink` / `foreground` | #18181B | #FAFAF9 | Texte principal, CTA plein |
| `paper` | #FAFAF9 | #0E0E10 | Fond écran |
| `surface` | #FFFFFF | #1C1C1F | Cartes |
| `accent` | #2D5BFF | #2D5BFF | Élément recommandé, champ actif, badges |
| `accentTint` | #E8EEFF | #E8EEFF | Fond d'icône accentué |
| `secondary` | #71717A | #A1A1AA | Texte secondaire |
| `hairline` | #EAEAE8 | #2A2A2E | Bordures de cartes |
| `tile` | #F4F4F5 | #26262A | Fonds d'icônes neutres |
| `success` (urgence verte) | #059669 | #34D399 | Pas urgent |
| `warning` (urgence orange) | #D97706 | #FBBF24 | Cette semaine |
| `danger` (urgence rouge) | #DC2626 | #F87171 | Urgent / erreur |

**Contraste élevé** (Réglages → Affichage) : `secondary` passe à #3F3F46 /
#D4D4D8 et `hairline` à #A1A1AA / #52525B via `InkTheme.highContrast`.

## Typographie
- **Corps** : SF Pro (`.rounded` via `appFont` pour les titres L99 hérités) —
  **minimum 16 pt** (senior-friendly)
- **CTA principal** : 17–22 pt semibold, hauteur bouton **≥ 72 pt**
  (`InkPrimaryButton`)
- Tout texte passe par `appFont(_:weight:)` → `@ScaledMetric` : suit le
  Dynamic Type système **et** le plancher choisi dans Réglages → Taille du
  texte (`AppFontScale`).

## Composants
- `InkCard` : surface blanche/sombre, bordure hairline 1 px (2 px ink si
  `emphasized`), rayon 16 pt continu.
- `InkPrimaryButton` : bouton plein encre (inverse en dark), ≥ 72 pt,
  jamais confondable avec un champ de saisie.
- `InkField` : champ bordé accent 1,5 pt, ≥ 56 pt.
- Badges d'urgence : pastille + libellé localisé (`UrgenceLevel`), couleurs
  `success`/`warning`/`danger` — jamais la couleur seule (icône + texte).

## Interaction
- Cible tactile **≥ 44×44 pt** (icônes avec `contentShape` élargi)
- Feedback press < 150 ms (opacity / scale 0.98)
- `prefersReducedMotion` : désactiver pulse et stagger
- Une seule action primaire par écran

## Navigation
- 3 onglets : Accueil, Scanner, Documents
- Réglages via toolbar (gear) — pas de 4e onglet
- Le reste (résultat, vocal, premium, famille…) en sheets via `AppRouter`

## Éviter
- Emojis comme icônes système (SF Symbols uniquement)
- Dégradés violet/rose « IA générique »
- Texte corps < 16 pt
- Multiplier les accents : un seul bleu accent, le reste en encre/nuances
- Réintroduire la palette L99 cyan/vert dans de nouveaux écrans
