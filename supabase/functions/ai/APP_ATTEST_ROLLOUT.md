# App Attest — rollout runbook

App Attest is implemented end-to-end but ships **inactive / monitor-only**. It does
nothing to current users until the steps below are done. Enforcement is the last
step and is gated on observing a real device pass verification.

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
   App ID `com.adminguide.monadmin`, then let Xcode refresh the provisioning
   profile. The entitlement is already wired (`MonAdmin.entitlements`).

2. **Apply the migration** to the live `MonAdmin` project (`ktyfebpdhtjxrzpgqjag`):
   ```bash
   supabase db push   # or run 20260626_app_attest.sql via the SQL editor
   ```

3. **Set edge-function env** (`SUPABASE_SERVICE_ROLE_KEY` is provided automatically):
   ```bash
   supabase secrets set APP_TEAM_ID=SPLML3CN76 APP_BUNDLE_ID=com.adminguide.monadmin
   # Enable the Apple certificate-chain check (recommended before enforcing):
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

5. **Enforce** once the device passes cleanly for a day:
   ```bash
   supabase secrets set APP_ATTEST_ENFORCE=true
   supabase functions deploy ai
   ```
   After this, requests without a valid assertion get `401`. Watch logs for a
   spike in `attestation required` (would indicate older app versions in the wild —
   keep monitor mode until the attested build is the floor).

## Rollback
Set `APP_ATTEST_ENFORCE` back to unset (or `false`) and redeploy — instantly
returns to monitor mode without an app update.
