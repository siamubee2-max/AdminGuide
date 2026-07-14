# AdminGuide — Android (Kotlin + Jetpack Compose)

Native Android port of the iOS **MonAdmin / AdminGuide** app (`ios/MonAdmin`) —
an AI assistant that helps seniors understand administrative mail. Scan a letter,
the AI explains it in plain language and recommends an action. Multi‑language
(fr / en / es / de / it / pt), Supabase sync, family sharing, voice mode.

Built to be **feature‑identical** to the SwiftUI app: same screens, navigation,
models, design system (Ink), localisation table, stores and backend contracts.

## Requirements

- Android Studio (Ladybug or newer) / Android Gradle Plugin 8.7
- JDK 17
- Android SDK Platform 35, min SDK 26
- Kotlin 2.1, Jetpack Compose (BOM 2024.12)

## Build & run

```bash
cd android
./gradlew assembleDebug          # build the debug APK
./gradlew installDebug           # install on a connected device/emulator
```

Or open the `android/` folder in Android Studio and Run.

## Configuration

App configuration mirrors the iOS `Config.xcconfig` keys. Supply them as Gradle
properties (e.g. in `~/.gradle/gradle.properties` or `-P` flags) — they are
compiled into `BuildConfig`:

| Property | Purpose |
|----------|---------|
| `ADMIN_API_BASE_URL` | Hono backend — AI analysis / reply / linking / B2B |
| `APP_API_KEY` | `X-App-Key` header (optional) |
| `SUPABASE_URL` | `https://xxx.supabase.co` |
| `SUPABASE_ANON_KEY` | Supabase anon key |

**Without a backend**, document analysis uses a local **mock**. **Without
Supabase**, data is cached locally (SharedPreferences) with sample documents.
As in iOS, when no billing key is configured the tier resolves to **Family**
(everything unlocked) so the app is fully usable in development.

## Architecture

```
app/src/main/java/store/inferencevision/monadmin/
  model/        AdminDocument, UrgenceLevel, DocumentCategory, AppLanguage,
                FamilyMember, HistoryAction, settings, samples  (= iOS Models)
  design/       Ink theme, tokens, components, SF‑Symbol→Material icon map
  l10n/         L10n — fr/en/es/de/it/pt table (= iOS L10n.swift, verbatim)
  data/         Stores (Settings/Document/History/Family/Usage/Premium),
                Router, AppEnvironment (ViewModel), Persistence  (= iOS Stores)
  service/      AIService, Backend/Supabase clients, Linking/B2B, Notifications,
                Speech + TTS controllers, AppConfig  (= iOS Services)
  ui/           RootView, SheetHost, and every screen under ui/screens/
```

### Mapping to iOS

| iOS | Android |
|-----|---------|
| `@Observable` stores + `AppEnvironment` | `AppEnvironment : ViewModel` + Compose state stores |
| `AppRouter` + `.sheet(item:)` | `Router` + `SheetHost` full‑screen modal |
| `TabView` (3 tabs) | `NavigationBar` (Home / Scanner / Documents) |
| SwiftUI `InkTheme` / `L99Theme` | `design/Theme.kt` (Ink tokens) |
| `UserDefaults` (`l99.*` keys) | `Persistence` (SharedPreferences, same keys) |
| `SupabaseRESTClient` (device‑scoped) | `SupabaseClient` (anonymous auth + PostgREST) |
| VisionKit scan + Vision OCR | CameraX/photo picker + backend `ai/analyze` (or mock) |
| `AVSpeechSynthesizer` / Speech | `TextToSpeech` / `SpeechRecognizer` |
| Local notifications | `AlarmManager` + `NotificationCompat` |
| RevenueCat | Play Billing / RevenueCat Android (not wired — dev‑unlocked) |

## Screens

Onboarding (choice / senior / helper / code), Home, Scanner, Documents, Document
detail (read‑aloud, copy, share, reminders, response templates, family share),
Analysis result (save + AI reply), Settings, Dashboard, History, Family,
Premium, Voice mode, Trust, FranceConnect, Pro (B2B), Community, Article,
Privacy / Terms (bundled HTML) and FAQ.

## Notes / not ported

- On‑device OCR (iOS Foundation Models) → the backend path is used, with ML Kit
  as a drop‑in option.
- App Attest → Play Integrity (left out of this port).
- Real in‑app purchases (Play Billing) are stubbed; the paywall shows the
  "not configured" state and everything is unlocked in dev, exactly like iOS.
