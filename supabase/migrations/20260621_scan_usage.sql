-- ═══════════════════════════════════════════════════════════════════════════
-- MonAdmin — Server-authoritative free-tier scan usage
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Why: the free monthly scan limit used to live only in the client
-- (UsageStore + UserDefaults), so it could be reset by editing local storage
-- or by a patched client. This moves the counter and the limit into the DB.
--
-- Identity: the app uses Supabase anonymous auth (one anon user per install),
-- so the counter is keyed on auth.uid(). This defeats local tampering, but a
-- full app reinstall still mints a new anonymous user and resets the count.
-- Reinstall-proofing requires a stable device identity (DeviceCheck / App
-- Attest); track that as a follow-up.
--
-- Idempotent: safe to run multiple times.

-- Counter: one row per (user, UTC month). Writes happen ONLY through
-- consume_scan() below — there is no UPDATE/INSERT policy for clients.
CREATE TABLE IF NOT EXISTS scan_usage (
  user_id    UUID NOT NULL DEFAULT auth.uid(),
  month      TEXT NOT NULL,                 -- 'YYYY-MM' in UTC
  count      INT  NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (user_id, month)
);

ALTER TABLE scan_usage ENABLE ROW LEVEL SECURITY;

-- Owner may READ their own usage (for display). No write policy on purpose:
-- the SECURITY DEFINER function is the only write path.
DROP POLICY IF EXISTS "Own usage read" ON scan_usage;
CREATE POLICY "Own usage read" ON scan_usage FOR SELECT TO authenticated
  USING (user_id = auth.uid());

-- Atomic check-and-increment. SECURITY DEFINER so it can write past RLS while
-- the limit stays server-defined (clients cannot pass or tamper with it).
-- Returns the remaining scans after consuming, or -1 when the monthly limit is
-- already reached (in which case nothing is consumed).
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

-- Read remaining scans without consuming (for display).
CREATE OR REPLACE FUNCTION scan_remaining()
RETURNS INT
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT GREATEST(0, 2 - COALESCE((
    SELECT count FROM scan_usage
    WHERE user_id = auth.uid()
      AND month = to_char((NOW() AT TIME ZONE 'UTC'), 'YYYY-MM')
  ), 0));
$$;

-- Only authenticated users may call these; the public anon role may not.
REVOKE ALL ON FUNCTION consume_scan()   FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION scan_remaining() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION consume_scan()   TO authenticated;
GRANT EXECUTE ON FUNCTION scan_remaining() TO authenticated;
