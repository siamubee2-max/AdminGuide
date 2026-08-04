-- ═══════════════════════════════════════════════════════════════════════════
-- MonAdmin — Premium bypass for the server-side scan quota
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Why: the AI Edge Function now consumes the free-scan quota server-side
-- (consume_scan) so a patched client can't get unlimited billable analyses.
-- But the quota must not throttle paying subscribers. This table records the
-- server-known premium entitlements; consume_scan()/scan_remaining() bypass
-- the limit while an entitlement is current.
--
-- Population: rows are written ONLY with the service role — by the RevenueCat
-- webhook (to be deployed; see https://www.revenuecat.com/docs/webhooks) or by
-- an operator. No client write path exists, so a device cannot grant itself
-- premium.
--
-- Idempotent: safe to run multiple times.

CREATE TABLE IF NOT EXISTS premium_entitlements (
  user_id    UUID PRIMARY KEY,
  product    TEXT NOT NULL,                -- e.g. 'essential_monthly', 'family_monthly'
  expires_at TIMESTAMPTZ NOT NULL,         -- entitlement valid until (renewal pushes it forward)
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE premium_entitlements ENABLE ROW LEVEL SECURITY;

-- Owner may read their own entitlement (for display/debug). No client write
-- policy on purpose: only the service role (webhook/operator) writes.
DROP POLICY IF EXISTS "Own entitlement read" ON premium_entitlements;
CREATE POLICY "Own entitlement read" ON premium_entitlements FOR SELECT TO authenticated
  USING (user_id = auth.uid());

-- Current premium status for a user. SECURITY DEFINER helper shared by the
-- two quota functions below.
CREATE OR REPLACE FUNCTION is_premium(p_uid UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM premium_entitlements
    WHERE user_id = p_uid AND expires_at > NOW()
  );
$$;

-- Sentinel returned to premium users instead of a real countdown.
-- Kept as a plain large value so existing clients (which only compare to -1
-- and to 0) keep working unchanged.
-- Re-create consume_scan() with the premium bypass. Same contract as before:
-- remaining scans after consuming, or -1 when the limit is reached.
CREATE OR REPLACE FUNCTION consume_scan()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  c_free_limit CONSTANT INT := 2;   -- server-authoritative free monthly limit
  v_uid   UUID := auth.uid();
  v_month TEXT := to_char((NOW() AT TIME ZONE 'UTC'), 'YYYY-MM');
  v_count INT;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not authenticated';
  END IF;

  -- Paying subscribers are never throttled and consume nothing.
  IF is_premium(v_uid) THEN
    RETURN 9999;
  END IF;

  INSERT INTO scan_usage (user_id, month, count)
  VALUES (v_uid, v_month, 0)
  ON CONFLICT (user_id, month) DO NOTHING;

  -- Lock the row so concurrent scans can't both slip past the limit.
  SELECT count INTO v_count
  FROM scan_usage
  WHERE user_id = v_uid AND month = v_month
  FOR UPDATE;

  IF v_count >= c_free_limit THEN
    RETURN -1;                       -- limit reached, nothing consumed
  END IF;

  UPDATE scan_usage
  SET count = count + 1, updated_at = NOW()
  WHERE user_id = v_uid AND month = v_month;

  RETURN c_free_limit - (v_count + 1);
END;
$$;

-- Same bypass for the read-only variant.
CREATE OR REPLACE FUNCTION scan_remaining()
RETURNS INT
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT CASE
    WHEN is_premium(auth.uid()) THEN 9999
    ELSE GREATEST(0, 2 - COALESCE((
      SELECT count FROM scan_usage
      WHERE user_id = auth.uid()
        AND month = to_char((NOW() AT TIME ZONE 'UTC'), 'YYYY-MM')
    ), 0))
  END;
$$;

-- is_premium is an internal helper: callable by the quota functions (which run
-- as definer) but not directly by clients.
REVOKE ALL ON FUNCTION is_premium(UUID) FROM PUBLIC, anon, authenticated;
