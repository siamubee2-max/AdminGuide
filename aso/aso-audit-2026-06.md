# AdminGuide — ASO audit & plan (June 2026)

Primary market: **fr-FR**. Applied changes are in `ios/AppStoreConnect/metadata/fr-FR/`
(fastlane deploy). en-US should mirror the structure with **per-market keyword research**, not translation.

---

## 0. Headline decision — brand alignment (confirm before deploy)

The App Store **name** was `MonAdmin`, but the app's display name is **AdminGuide**
(`CFBundleDisplayName`), the domain is `adminguide.app`, and the description said "MonAdmin."
Users searching "AdminGuide" would not find "MonAdmin." All metadata is now aligned to
**AdminGuide**. If `MonAdmin` was intentional, revert `name.txt`/`description.txt` — but the
inconsistency itself was costing both visibility and trust.

---

## 1. Visibility (search & browse)

| Field | Before | After | Why |
|---|---|---|---|
| Name (30) | `MonAdmin` (8, no keyword) | `AdminGuide – Courrier senior` (28) | Brand + 2 high-value terms (courrier, senior). "Admin" indexed free from the brand. |
| Subtitle (30) | `Courriers admin simplifiés` | `Scanner IA de vos démarches` (27) | Distinct terms (scanner, IA, démarches) — **no overlap** with name. |
| Keywords (100) | **105 — over limit** | 100 exactly | Was rejected/truncated. Dedup vs name/subtitle, singular, no spaces. |
| Category | Productivity (assumed) | keep | Apple adds the category to search automatically — don't repeat it in keywords. |

**Keyword field:** `facture,impôt,CAF,CPAM,mutuelle,retraite,aidant,vocal,document,lettre,pension,assurance,banque,santé`
— organism/topic terms a senior or aidant actually searches; deliberately **excludes** courrier/senior/scanner/IA/admin/démarche (already in name/subtitle) and the category name.

Rejected as low-relevance despite volume: generic "scan", "PDF", "traduction" — high impressions, poor conversion for this audience.

## 2. Conversion (product page)

- **Description**: rewritten — removed the internal codename **"L99"** (meaningless to users), corrected languages **3 → 6**, added the **on-device privacy** and **Siri** differentiators. Hook (pre-fold) leads with the core benefit: photograph a letter → AI explains it + a colour urgency code.
- **Promotional text** (updatable anytime, no review): benefit-led + privacy; rotate per release/event.
- **Claim accuracy** (ASO cross-checks against `app-store-review`): the on-device line is phrased "peut se faire sur votre iPhone (iOS 26)" — accurate, since on-device is conditional (iOS 26 + Apple Intelligence) with a backend fallback. Do **not** harden it to an absolute "never leaves your phone" until on-device is the only path.

### Screenshot order (benefit captions, not feature labels)
1. **Un courrier, expliqué en clair** — the analysis result with the urgency badge (primary value).
2. **L'urgence en un coup d'œil** — vert/orange/rouge (core differentiator).
3. **Vos courriers restent privés** — on-device/privacy (timely differentiator).
4. Mode vocal & Siri · 5. Partage famille · 6. Accessibilité (grands textes).
Never put onboarding/splash in slots 1–3.

## 3. Custom Product Pages (capacity: 70 pages; approved pages also rank for assigned keywords)

| Page | Audience | First screenshot / message | Assigned keywords / channel | Metric |
|---|---|---|---|---|
| `CPP-Seniors` | Seniors / aidants (B2C) | "Un courrier, expliqué" + urgency | aidant, courrier senior, démarches | Impression→install CR |
| `CPP-EHPAD` | Retirement homes (B2B) | Dashboard multi-résidents + "Gagnez du temps sur le courrier des résidents" | EHPAD, maison de retraite, gestion courrier — Search Ads B2B group | Install + B2B lead form |

Each CPP gets its own URL for ad campaigns; localize independently. Name them descriptively in App Store Connect for tracking.

## 4. Experiment (Product Page Optimization)

- **Hypothesis:** leading screenshot = "analysis result with urgency badge" converts better than "camera/scanner" screen.
- **Treatments (≤3):** T1 result-first (current), T2 scanner-first, T3 privacy-first.
- **Locales:** fr-FR only (primary, enough traffic). **Metric:** impression→download CR. **Decision rule:** adopt a treatment at ≥90% confidence after ≥7 days.

## 5. In-App Events & ratings (ASO-owned)

- **In-App Event** idea: "Période fiscale — scannez votre avis d'impôt" (Special Event) timed to the French tax window; appears in Search/Today, re-engages lapsed users.
- **Ratings:** prompt with `RequestReviewAction` **after a successful analysis** (a positive moment), never on launch, onboarding, or error. Add a persistent "Noter l'app" deep link in Settings (`...?action=write-review`). Respond to negative reviews; mine their wording for future keywords.

## 6. Compliance cross-check (hand to `app-store-review`)
Verify before submit: character limits (done), screenshot device sizes, `PrivacyInfo.xcprivacy`, subscription disclosure text (present in description), and that screenshots match the real UI.
