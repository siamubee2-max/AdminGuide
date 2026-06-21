# AdminGuide — Fiche de distribution App Store Connect (juin 2026)

Consolidates the ASC submission record, screenshots, and monetization for AdminGuide
(seniors + aidants B2C; EHPAD B2B). Primary locale **fr-FR**. Cross-references the
files already in `ios/AppStoreConnect/`.

---

## ⚠️ Decisions / blockers to resolve before submit

1. **Brand consistency.** Three names exist in the repo: `MonAdmin` (old ASC name), `AdminGuide`
   (app display name + `adminguide.app`), and `MonAdmin – Scanner Courrier` (old `aso/app-store-metadata.md`).
   **Decision applied: AdminGuide.** Note a near-collision competitor **"MyAdmin IA"** — AdminGuide is the
   safer, more distinct mark. Confirm and retire the `MonAdmin` strings everywhere.
2. **Screenshots — RESOLVED.** Real app-UI captures generated from the XCUITest target and placed in
   `screenshots/fr-FR/iphone-6.9/` (1320×2868) and `screenshots/fr-FR/ipad-13/` (2064×2752). The HTML
   mock-ups (`screenshots/preview/*.html`) are superseded. 6.7" dropped — not required when 6.9" is
   supplied, and no 6.7" simulator is installed (smaller iPhones scale from the 6.9" set).
3. **Privacy claim accuracy (fixed).** Earlier metadata claimed "documents never leave your phone." Saved
   documents **sync to Supabase** (per-user RLS). Corrected to: *on-device analysis possible; stored docs
   encrypted + isolated to your account.* Privacy nutrition labels must match this (see `app-privacy/`).
4. **Xcode 26 / SDK 26** required for uploads after 2026-04-28 — project already targets iOS 26. ✓

---

## 1. Distribution record (ASC fields)

| Field | Value | Source |
|---|---|---|
| Name (30) | `AdminGuide – Courrier senior` (28) | `metadata/fr-FR/name.txt` |
| Subtitle (30) | `Scanner IA de vos démarches` (27) | `subtitle.txt` |
| Keywords (100) | `facture,impôt,CAF,CPAM,mutuelle,…,santé` (100) | `keywords.txt` |
| Primary category | **Productivity** · Secondary **Utilities** | `aso/app-store-metadata.md` |
| Age rating | confirm via `age-rating/questionnaire.md` → expected **4+** (no objectionable content) | existing |
| Privacy policy URL | https://adminguide.app/legal/privacy-policy.html | `privacy_policy_url.txt` |
| Support / marketing URL | adminguide.app | `support_url.txt` |
| Export compliance | `ITSAppUsesNonExemptEncryption: false` (HTTPS only, no proprietary crypto) | `export-compliance.md`, Info.plist |
| Privacy manifest | `MonAdmin/PrivacyInfo.xcprivacy` present ✓ — verify it matches the labels below | repo |
| Review notes + demo | `review/notes.txt`, `review/contact.json` — **must include demo path**: app works without login; AI analysis works on sample doc | existing |

**Privacy nutrition labels** (must match manifest + reality — see `app-privacy/nutrition-labels.md`):
data collected = scanned document text + email (account), **linked to user**, stored encrypted (Supabase RLS),
**not used for tracking** → no ATT prompt. AI calls go to backend proxy (server-side keys) or on-device.

## 2. Screenshots

Existing sets (fr-FR): `iphone-6.9/`, `iphone-6.7/`, `ipad-13/` — 5 each: accueil, scanner, résultat, documents, vocal.
- **Required for 2026:** 6.9" iPhone (primary) + 13" iPad (app is universal, `TARGETED_DEVICE_FAMILY 1,2`). ✓ done.
- **Done:** real captures generated via `xcodebuild test` on iPhone 17 Pro Max (6.9", 1320×2868) and iPad Pro 13" M5 (2064×2752); written to `screenshots/fr-FR/`. Re-run those two tests after UI changes to refresh.
- Caption order + benefit copy: see `aso/aso-audit-2026-06.md` §"Screenshot order" (result-with-urgency first, privacy third). Captions are ASO-owned; keep them accurate to the shown UI.

## 3. Monetization

### B2C — In-App subscriptions (StoreKit / RevenueCat)
Products already wired (`PremiumStore.swift`): entitlements `premium` (Essentiel) + `family` (Famille);
offering packages `$rc_monthly`, `$rc_annual`, `$rc_family_monthly`, `$rc_family_annual`.

| Tier | Entitlement | Recommended price | Rationale |
|---|---|---|---|
| **Gratuit** | — | 0 | Discovery: limited scans/month (funnel). |
| **Essentiel** | `premium` | **4,99 €/mois · 39,99 €/an** (−33%) | Matches direct competitor SOS Papier; within Western-EU yearly median band. |
| **Famille** | `family` | **9,99 €/mois · 79,99 €/an** (−33%) | 5 proches + alertes aidants + export PDF justify the step up (= SOS Papier "Pro" anchor). |

- **Intro offer:** 7-day free trial on annual (trials are standard in the category; lifts annual conversion).
- **Compliance:** price/duration/auto-renew shown before purchase ✓ (in description + paywall). Restore Purchases must work. No external purchase links (Guideline 3.1.1). Annual emphasized (productivity monthly-heavy at 77%, but annual drives LTV).
- Set localized/PPP pricing via the `asc-ppp-pricing` flow; price tiers per Apple's matrix, not raw FX.

### B2B — EHPAD (NOT App Store IAP)
Per-establishment SaaS sold **direct** (Apple Business Manager / contract) — B2B doesn't require IAP.
Existing backend pricing (`backend/src/routes/b2b.ts`): **Starter 79 €/mois** (≤20 résidents) · **Pro 149 €/mois** (≤50).
Lead capture via `/api/b2b/contact`. Keep this off the consumer App Store page (use the EHPAD Custom Product Page).

## 4. Étude de marché (juin 2026)

### Direct competitors (FR, admin-document AI)
| App | Modèle | Prix | Note |
|---|---|---|---|
| **SOS Papier** | freemium | Premium 4,99 €/mo · 39,99 €/an ; Pro 9,99 €/mo · 79,99 €/an ; free 3 scans/mo | Closest pricing benchmark |
| **MyAdmin IA** | freemium (Mistral, 8 "experts") | free Discovery + premium (≈100 analyses/mo) | **Name collision risk** w/ "MonAdmin" |
| **SwiftScan AI** | ~25 €/an | scan + AI summary/translate | Generic scanner, not admin-specific |
| Adobe Scan / Scanner Pro | freemium | — | Pure scanning, no admin explanation |

### Benchmarks (2026, RevenueCat/Adapty)
- Productivity = monthly-dominant (77%); median annual ≈ $24.95.
- **Europe is now the priciest region** (+29–39% vs NA); Western-EU medians ≈ **$17.89/mo, $26.64/yr**.
- 95% of subscription revenue accrues to the top 10% of apps → differentiation + retention matter more than price.

### Positioning / moat
None of the competitors target **seniors + aidants + EHPAD** specifically. AdminGuide's edge:
**accessibility-first** (Dynamic Type, VoiceOver — now shipped), **on-device analysis** (privacy), **voice + Siri**,
**family sharing**, and a **B2B EHPAD** channel competitors lack. Price at parity with SOS Papier (don't undercut —
the category proves willingness to pay), and win on trust/clarity/accessibility, not on being cheapest.

### Sources
- https://sospapier.com/ · https://myadminia.com/ · https://apps.apple.com/fr/app/swiftscan-ai-scanner/id834854351
- https://www.revenuecat.com/state-of-subscription-apps-2026-productivity/ · https://adapty.io/state-of-in-app-subscriptions/
