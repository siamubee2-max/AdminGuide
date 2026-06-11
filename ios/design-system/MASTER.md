# MonAdmin — Design System L99 (iOS 26 Liquid Glass)

## Identité
- **Produit** : Assistant administratif IA pour seniors (MonAdmin / AdminGuide)
- **Plateforme** : SwiftUI natif, iOS 26+, Liquid Glass
- **Style** : Accessible & Ethical — WCAG AAA, contrastes élevés, cibles tactiles larges

## Couleurs sémantiques (L99)
| Token | Light | Dark | Usage |
|-------|-------|------|-------|
| `primary` | #0891B2 | #22D3EE | Actions principales, liens |
| `accent` | #059669 | #34D399 | Succès, CTA secondaire |
| `background` | #ECFEFF | #0F172A | Fond écran |
| `foreground` | #164E63 | #ECFEFF | Texte principal |
| `surface` | glass regular | glass regular | Cartes, barres |
| `destructive` | #DC2626 | #F87171 | Urgent / erreur |
| `urgence.vert` | #059669 | #34D399 | Pas urgent |
| `urgence.orange` | #D97706 | #FBBF24 | Cette semaine |
| `urgence.rouge` | #DC2626 | #F87171 | Urgent |

## Typographie
- **Titres** : SF Pro Rounded, Bold / Heavy
- **Corps** : SF Pro, Regular — **minimum 16 pt** (senior-friendly)
- **CTA principal** : 20–22 pt, hauteur bouton **≥ 72 pt**
- **Échelle** : 14 / 16 / 18 / 20 / 24 / 30 / 36 (× multiplicateur accessibilité)

## Liquid Glass (iOS 26)
- Toujours regrouper les surfaces vitrées dans `GlassEffectContainer`
- `.glassEffect(.regular.tint(...).interactive())` sur contrôles tactiles uniquement
- Onglets : barre native système (TabView) — pas de fond opaque custom
- Modales : scrim 40–60 %, contenu en glass `.rect(cornerRadius: 24)`
- **Anti-patterns** : glass sur chaque ligne de liste, imbrication excessive, fond opaque derrière le verre

## Interaction
- Cible tactile **≥ 44×44 pt** (icônes avec `contentShape` élargi)
- Feedback press < 150 ms (opacity / scale 0.98)
- `prefersReducedMotion` : désactiver pulse et stagger
- Une seule action primaire par écran

## Navigation
- 3 onglets : Accueil, Scanner, Documents
- Réglages via toolbar (gear) — pas 4e onglet
- Stack pour résultat scan, vocal, premium

## Éviter
- Emojis comme icônes système (SF Symbols uniquement)
- Dégradés violet/rose « IA générique »
- Texte corps < 16 pt
