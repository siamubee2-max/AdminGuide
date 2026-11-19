-- ═══════════════════════════════════════════════════════════════════════════
-- MonAdmin — Persist the "6 questions" insights on documents
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Why: PR #17 added four optional fields to the analysis payload. The iOS
-- client keeps them locally and re-attaches them after every fetch
-- (DocumentStore.mergingLocalInsights) precisely because the remote table has
-- nowhere to put them — so a reinstall, or opening the app on another device,
-- silently drops them. This migration gives the table the columns.
--
-- ORDERING (important): apply this migration BEFORE shipping a client build
-- that sends these columns. PostgREST rejects unknown columns, so an insert
-- carrying them against the old schema fails and the document is not saved.
-- Run `supabase db push` (or ./supabase/deploy.sh) first; the app goes through
-- App Store review, which normally leaves plenty of slack.
--
-- The columns are nullable and Swift encodes nil with encodeIfPresent, so a
-- document with no insights omits the keys entirely and works against either
-- schema. Only a document that actually carries insights needs the columns.
--
-- Idempotent: safe to run multiple times (IF NOT EXISTS / DROP + ADD).
--
-- Contract mirrors supabase/functions/ai/analysisSchema.ts:
--   actions         0..3 codes from the fixed list below, most useful first
--   risk_signals    0..5 factual phrases, never a verdict
--   scam_risk       NULL = not evaluated. Never coalesced to 'aucun'.
--   family_summary  short plain-language summary for a relative (<= 400 chars)

ALTER TABLE documents ADD COLUMN IF NOT EXISTS actions TEXT[];
ALTER TABLE documents ADD COLUMN IF NOT EXISTS risk_signals TEXT[];
ALTER TABLE documents ADD COLUMN IF NOT EXISTS scam_risk TEXT;
ALTER TABLE documents ADD COLUMN IF NOT EXISTS family_summary TEXT;

-- `scam_risk` is a closed set: an unknown value would decode to nil on the
-- client and read as "not evaluated", which is the safe direction, but the
-- check keeps the column from accumulating garbage and makes adding a level an
-- explicit, reviewed migration rather than a silent drift.
--
-- No CHECK on `actions`: the code list is extended by the Edge function and the
-- iOS enum together, and a stale constraint there would fail document writes
-- for a value that is only ever used as a display label.
ALTER TABLE documents DROP CONSTRAINT IF EXISTS documents_scam_risk_check;
ALTER TABLE documents ADD CONSTRAINT documents_scam_risk_check
  CHECK (scam_risk IS NULL OR scam_risk IN ('aucun', 'a_verifier', 'eleve'));
