-- MonAdmin Supabase Schema
-- Run this in the SQL Editor of your Supabase project.
--
-- Security model: each row is owned by an authenticated user (Supabase
-- anonymous auth — one anonymous user per device). RLS scopes every row to
-- its owner via `user_id = auth.uid()`. The public anon key alone (role
-- `anon`) gets NO access; clients must sign in anonymously and send the
-- resulting user JWT. Enable "Allow anonymous sign-ins" in Auth settings.

-- Documents table
CREATE TABLE IF NOT EXISTS documents (
  id BIGSERIAL PRIMARY KEY,
  user_id UUID DEFAULT auth.uid(),
  device_id TEXT NOT NULL,
  type TEXT NOT NULL,
  organisme TEXT NOT NULL,
  titre TEXT NOT NULL,
  urgence TEXT NOT NULL DEFAULT 'vert',
  urgence_label TEXT NOT NULL DEFAULT '',
  urgence_icon TEXT NOT NULL DEFAULT '',
  montant TEXT,
  date_limite TEXT,
  explication TEXT NOT NULL DEFAULT '',
  action TEXT NOT NULL DEFAULT '',
  categorie TEXT NOT NULL DEFAULT 'tous',
  image_uri TEXT,
  date_ajout TEXT NOT NULL,
  contenu_brut TEXT,
  -- "6 questions" insights from the analysis (all optional; see
  -- supabase/migrations/20261119_documents_insights.sql). NULL = not
  -- evaluated, which must never be read as "no risk".
  actions TEXT[],
  risk_signals TEXT[],
  scam_risk TEXT CHECK (scam_risk IS NULL OR scam_risk IN ('aucun', 'a_verifier', 'eleve')),
  family_summary TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_documents_device_id ON documents(device_id);
CREATE INDEX IF NOT EXISTS idx_documents_user_id ON documents(user_id);

-- History actions table
CREATE TABLE IF NOT EXISTS history_actions (
  id TEXT PRIMARY KEY,
  user_id UUID DEFAULT auth.uid(),
  device_id TEXT NOT NULL,
  type TEXT NOT NULL,
  timestamp BIGINT NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  document_id TEXT,
  document_title TEXT,
  metadata JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_history_device_id ON history_actions(device_id);
CREATE INDEX IF NOT EXISTS idx_history_user_id ON history_actions(user_id);
CREATE INDEX IF NOT EXISTS idx_history_timestamp ON history_actions(timestamp DESC);

-- Family members table
CREATE TABLE IF NOT EXISTS family_members (
  id TEXT PRIMARY KEY,
  user_id UUID DEFAULT auth.uid(),
  device_id TEXT NOT NULL,
  prenom TEXT NOT NULL,
  nom TEXT,
  telephone TEXT,
  email TEXT,
  avatar TEXT NOT NULL DEFAULT '',
  role TEXT NOT NULL DEFAULT 'viewer',
  date_ajout TEXT NOT NULL,
  dernier_acces TEXT,
  notifications_actives BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_family_device_id ON family_members(device_id);
CREATE INDEX IF NOT EXISTS idx_family_user_id ON family_members(user_id);

-- Shared documents table
CREATE TABLE IF NOT EXISTS shared_documents (
  id BIGSERIAL PRIMARY KEY,
  user_id UUID DEFAULT auth.uid(),
  device_id TEXT NOT NULL,
  document_id BIGINT NOT NULL,
  shared_with TEXT[] NOT NULL DEFAULT '{}',
  shared_at TEXT NOT NULL,
  message TEXT,
  notified BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_shared_docs_device_id ON shared_documents(device_id);
CREATE INDEX IF NOT EXISTS idx_shared_user_id ON shared_documents(user_id);

-- Settings table (one row per device)
CREATE TABLE IF NOT EXISTS settings (
  device_id TEXT PRIMARY KEY,
  user_id UUID DEFAULT auth.uid(),
  data JSONB NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_settings_user_id ON settings(user_id);

-- Enable Row Level Security
ALTER TABLE documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE history_actions ENABLE ROW LEVEL SECURITY;
ALTER TABLE family_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE shared_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE settings ENABLE ROW LEVEL SECURITY;

-- Per-user isolation: only the owning authenticated user can read/write their
-- own rows. The public `anon` role gets no access at all.
CREATE POLICY "Own rows" ON documents        FOR ALL TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "Own rows" ON history_actions  FOR ALL TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "Own rows" ON family_members   FOR ALL TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "Own rows" ON shared_documents FOR ALL TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "Own rows" ON settings         FOR ALL TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- Auto-update updated_at trigger
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER documents_updated_at
  BEFORE UPDATE ON documents
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE TRIGGER settings_updated_at
  BEFORE UPDATE ON settings
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();
