# App Attest — rollout runbook

App Attest is implemented end-to-end but ships **inactive / monitor-only**. It does
nothing to current users until the steps below are done. Enforcement is the last
step and is gated on observing a real device pass verification.

> ## ⚠️ Mise à jour du 03/12/2026 — la racine Apple n'est plus « recommandée »
>
> Un PoC local contre `verifyAttestation()` a montré qu'**en l'absence de
> `APPLE_APP_ATTEST_ROOT_CA_PEM`, une attestation entièrement auto-signée est
> acceptée** : le nonce est vérifié dans une extension du certificat *feuille*,
> que l'attaquant signe lui-même, et `verifyChain()` n'est jamais appelé. Résultat
> observé : `{"ok":true}` + clé enregistrée en base. Avec la racine Apple
> configurée, le même objet est rejeté (`chain-invalid`).
>
> Conséquence : **activer `APP_ATTEST_ENFORCE` sans racine ne protège de rien.**
> C'est désormais appliqué par le code, pas seulement par ce document :
> - `ai/index.ts` répond **503 `attestation_misconfigured`** si
>   `APP_ATTEST_ENFORCE=true` et que la racine est absente (fail-secure) ;
> - `supabase/deploy.sh` avertit explicitement dans ce cas.

## What's in place
- **iOS** (`AppAttestService` + `BackendAPIClient`): generates a hardware key,
  registers it once against a server challenge, attaches a per-request assertion.
  No-op on Simulator / unsupported devices / any failure.
- **Server** (`appAttest.ts` + `ai/index.ts`): `/attest-challenge`, `/attest`, and a
  per-request assertion gate. Monitor mode by default — verifies and logs, never
  rejects.
- **DB** (`migrations/20260626_app_attest.sql`): `app_attest_keys`,
  `app_attest_challenges` (RLS on, service-role only).

## Activation steps

1. **Provision the capability** (Apple Developer portal): enable *App Attest* for
   App ID `com.vibecode.monadminai.joqnph`, then let Xcode refresh the provisioning
   profile. The entitlement is already wired (`MonAdmin.entitlements`).

2. **Apply the migration** to the live project (référence projet : celle de
   `PROJECT_REF` dans `supabase/deploy.sh` — source de vérité unique) :
   ```bash
   supabase db push   # or run 20260626_app_attest.sql via the SQL editor
   ```

3. **Set edge-function env** (`SUPABASE_SERVICE_ROLE_KEY` is provided automatically):
   ```bash
   supabase secrets set APP_TEAM_ID=SPLML3CN76 APP_BUNDLE_ID=com.vibecode.monadminai.joqnph
   # OBLIGATOIRE avant toute mise en enforcement : sans cette racine, la chaîne
   # de certification n'est pas vérifiée et une attestation forgée est acceptée.
   curl -fsSL https://www.apple.com/certificateauthority/Apple_App_Attestation_Root_CA.pem \
     -o /tmp/apple_attest_root.pem
   supabase secrets set APPLE_APP_ATTEST_ROOT_CA_PEM="$(cat /tmp/apple_attest_root.pem)"
   # APP_ATTEST_ENFORCE stays unset (monitor mode) for now.
   ```

4. **Deploy** the function and **run on a real device** (Debug uses the
   `development` App Attest environment):
   ```bash
   supabase functions deploy ai
   ```
   Trigger a document analysis, then check logs:
   ```bash
   supabase functions logs ai | grep AppAttest
   ```
   - Expect `registration` to succeed once, then **no** `assertion failed` lines.
   - If you see `nonce-mismatch`, `chain-invalid`, `bad-signature`, etc., fix
     before enforcing — monitor mode means real users are unaffected meanwhile.

5. **Enforce** once the device passes cleanly for a day, **et seulement si**
   `APPLE_APP_ATTEST_ROOT_CA_PEM` est défini (sinon la fonction répond 503) :
   ```bash
   supabase secrets list | grep APPLE_APP_ATTEST_ROOT_CA_PEM   # doit exister
   supabase secrets set APP_ATTEST_ENFORCE=true
   supabase functions deploy ai
   ```
   After this, requests without a valid assertion get `401`. Watch logs for a
   spike in `attestation required` (would indicate older app versions in the wild —
   keep monitor mode until the attested build is the floor).

## Rollback
Set `APP_ATTEST_ENFORCE` back to unset (or `false`) and redeploy — instantly
returns to monitor mode without an app update.

## Quota de scans côté serveur (`ENFORCE_SCAN_QUOTA`)

Même logique de déploiement progressif que l'App Attest ci-dessus :

1. **Monitor (défaut)** : la fonction appelle `consume_scan()` avec le JWT
   utilisateur transmis par l'app (`Authorization: Bearer …`) et journalise le
   verdict (`ok` / `exhausted` / `no-auth` / `error`) sans jamais bloquer.
2. Vérifier dans les logs que les clients à jour envoient bien leur JWT
   (verdict `ok`), et que la migration `20260804_premium_scan_bypass.sql` est
   appliquée (les abonnés doivent obtenir `ok` via le bypass premium).
3. `supabase secrets set ENFORCE_SCAN_QUOTA=true` : `exhausted` → 429,
   absence de JWT → 401. Un incident RPC (`error`) ne bloque jamais par défaut :
   le quota est un contrôle de **facturation**, pas une frontière de sécurité sur
   les données — on préfère la disponibilité pendant une panne Supabase.
   Pour inverser ce choix (503 sur incident), ajouter
   `supabase secrets set QUOTA_FAIL_CLOSED=true`.

Prérequis : alimenter `premium_entitlements` **avant** l'enforcement, sinon les
abonnés retomberaient sur le quota gratuit. C'est le rôle de la fonction Edge
`revenuecat` (`supabase/functions/revenuecat`, déployée par `deploy.sh`), qui
vérifie un secret partagé puis écrit la ligne depuis l'événement RevenueCat :

```bash
supabase secrets set REVENUECAT_WEBHOOK_AUTH="<chaîne aléatoire longue>"
# puis, dans le dashboard RevenueCat → Integrations → Webhooks :
#   URL    : https://<PROJECT_REF>.supabase.co/functions/v1/revenuecat
#   Header : Authorization: <la même valeur>
```

Côté app, `Purchases.configure(appUserID:)` reçoit désormais le `sub` du JWT
Supabase (`SupabaseAuth.persistedUserID()`) et `refreshTier()` relie la session
via `logIn(uid)` : sans cette identité partagée, le webhook ne saurait pas à quel
`auth.uid()` attribuer l'abonnement.
