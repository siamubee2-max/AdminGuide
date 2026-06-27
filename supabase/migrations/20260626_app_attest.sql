-- ═══════════════════════════════════════════════════════════════════════════
-- AdminGuide — App Attest key registry + challenge nonces
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Backs Apple App Attest verification in the `ai` edge function. The function
-- accesses these tables with the SERVICE ROLE only; RLS is enabled with NO
-- policies so anon/authenticated clients can never read or write them.
--
-- Idempotent: safe to run multiple times.

-- One row per attested device key. `public_key` is the base64 DER
-- SubjectPublicKeyInfo (P-256) extracted from the attestation certificate.
-- `sign_count` is the App Attest counter, monotonically increasing per use.
CREATE TABLE IF NOT EXISTS app_attest_keys (
  key_id      TEXT PRIMARY KEY,
  public_key  TEXT        NOT NULL,
  sign_count  BIGINT      NOT NULL DEFAULT 0,
  environment TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_seen   TIMESTAMPTZ
);

ALTER TABLE app_attest_keys ENABLE ROW LEVEL SECURITY;
-- No policies on purpose: only the service role (edge function) touches this.

-- Short-lived nonces issued for the one-time attestation step. Single-use:
-- the edge function deletes the row when it consumes the challenge.
CREATE TABLE IF NOT EXISTS app_attest_challenges (
  challenge   TEXT PRIMARY KEY,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE app_attest_challenges ENABLE ROW LEVEL SECURITY;

-- Housekeeping: drop attestation challenges older than 5 minutes. Called
-- opportunistically by the edge function; also safe to schedule via pg_cron.
CREATE OR REPLACE FUNCTION prune_app_attest_challenges()
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  DELETE FROM app_attest_challenges WHERE created_at < NOW() - INTERVAL '5 minutes';
$$;

REVOKE ALL ON FUNCTION prune_app_attest_challenges() FROM PUBLIC, anon, authenticated;
