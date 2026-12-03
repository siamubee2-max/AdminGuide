-- ═══════════════════════════════════════════════════════════════════════════
-- AdminGuide — Persistance des codes de liaison aidant ↔ senior
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Constat : les codes de liaison vivaient dans une `Map` en mémoire dans
-- backend/src/routes/linking.ts. Un redémarrage du backend (ou un déploiement
-- multi-instances) perdait tous les codes en cours, et deux instances ne
-- voyaient pas les mêmes codes : un senior pouvait valider un code que l'autre
-- instance ne connaissait pas.
--
-- Contenu de la table : code à 6 chiffres (secret à durée de vie courte, 24 h),
-- nom et téléphone de l'aidant, configuration du senior. Ce sont des données
-- personnelles : la table est donc fermée par défaut, pas seulement filtrée.
--
-- MODÈLE D'ACCÈS — POURQUOI AUCUNE POLICY :
-- le backend Bun utilise la clé `service_role`, et `service_role` contourne la
-- RLS par attribut (`BYPASSRLS`). Aucune policy n'est donc nécessaire pour lui.
-- Pour `anon` (clé publique, embarquée dans l'app) et `authenticated`, on veut
-- un refus total. La RLS est donc activée SANS policy : en l'absence de policy,
-- Postgres refuse par défaut ("deny all"), et le REVOKE des GRANT ci-dessous
-- retire en plus le privilège lui-même — sans GRANT, même une policy ajoutée
-- par erreur plus tard ne rouvrirait rien. C'est volontaire : ne pas ajouter de
-- policy sur cette table.
--
-- Le code n'est jamais renvoyé par une fonction SQL et n'est journalisé nulle
-- part ; la seule fonction expose un simple compteur de lignes purgées.
--
-- Idempotent : rejouable (IF NOT EXISTS, CREATE OR REPLACE, DROP POLICY IF
-- EXISTS, REVOKE rejouable). À appliquer avec `supabase db push`
-- (voir supabase/deploy.sh).

begin;

-- 1. Table des codes. `code` est la clé primaire : la collision à l'insertion
--    est détectée par Postgres (erreur 23505) et le backend retire un code.
create table if not exists public.linking_codes (
  code             text primary key,
  helper_name      text not null,
  helper_phone     text,
  senior_config    jsonb,
  created_at       timestamptz not null default now(),
  expires_at       timestamptz not null,
  linked_at        timestamptz,
  senior_device_id text
);

-- Purge et comptage des codes vivants passent par expires_at.
create index if not exists linking_codes_expires_at_idx
  on public.linking_codes (expires_at);

-- 2. Aucune policy ne doit subsister (voir l'en-tête). On supprime d'abord le
--    nom qu'utilisaient les anciennes tables du backend, puis toute policy
--    restante par une boucle : le fichier reste rejouable même si une policy a
--    été ajoutée à la main depuis.
drop policy if exists "Service role full access on linking_codes"
  on public.linking_codes;

do $$
declare
  existing_policy record;
begin
  for existing_policy in
    select policyname
    from pg_policies
    where schemaname = 'public' and tablename = 'linking_codes'
  loop
    execute format(
      'drop policy if exists %I on public.linking_codes',
      existing_policy.policyname
    );
  end loop;
end $$;

-- 3. RLS active, zéro policy : deny all pour anon/authenticated ; service_role
--    passe outre. Puis on retire les GRANT par défaut de Supabase, sinon le
--    privilège existerait indépendamment des policies.
alter table public.linking_codes enable row level security;

revoke all on table public.linking_codes from anon, authenticated;

-- Explicit pour que la table reste utilisable même si les default privileges du
-- schéma ne sont pas ceux de Supabase (le backend est le seul consommateur).
grant all on table public.linking_codes to service_role;

-- 4. Purge des codes expirés. SECURITY DEFINER pour pouvoir écrire alors que la
--    RLS est fermée ; search_path figé pour éviter tout détournement de schéma.
--    Ne renvoie qu'un nombre de lignes supprimées (aucune donnée personnelle).
create or replace function public.delete_expired_linking_codes()
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  v_deleted int;
begin
  delete from public.linking_codes where expires_at < now();
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

-- Le GRANT par défaut va à PUBLIC : on le retire, puis on rend l'exécution au
-- seul service_role (le backend), sinon l'appel RPC échouerait.
revoke all on function public.delete_expired_linking_codes()
  from public, anon, authenticated;
grant execute on function public.delete_expired_linking_codes()
  to service_role;

comment on table public.linking_codes is
  'Codes de liaison aidant ↔ senior (secret 6 chiffres, 24 h). RLS active SANS policy (deny all) : seul service_role y accède, car il contourne la RLS. GRANT anon/authenticated révoqués. Ne pas ajouter de policy.';

commit;
