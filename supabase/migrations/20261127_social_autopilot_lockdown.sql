-- ═══════════════════════════════════════════════════════════════════════════
-- AdminGuide — Verrouillage des tables du pipeline social (audit 27/11/2026)
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Constat (audit sécurité du 27/11/2026, finding H2) :
-- la migration 20260731154141 posait 14 policies `to anon` avec `using (true)`
-- sur six tables opérationnelles. La clé `anon` de Supabase est publique par
-- conception (elle est dans l'app et dans le dépôt) : n'importe qui pouvait donc
-- LIRE la file de publication et ÉCRIRE dedans — `social_schedule` compris, qui
-- alimente les publications TikTok/Instagram. C'est une injection de contenu
-- non authentifiée dès que le worker publie depuis cette table.
--
-- Plus grave encore : les vues `v_creative_todo`, `v_publish_media`,
-- `v_slot_leaderboard`, `v_ugc_vs_static` s'exécutent avec les droits de leur
-- propriétaire et CONTOURNENT la RLS des tables sous-jacentes. Retirer les
-- policies ne suffisait donc pas : les vues continuaient d'exposer les données
-- au rôle `anon`. D'où `security_invoker = on` + REVOKE des GRANT.
--
-- Modèle après migration :
--   * seul `service_role` (worker n8n, serveur) accède à ces tables/vues ;
--     il contourne la RLS par attribut, aucune policy n'est nécessaire ;
--   * `anon` et `authenticated` n'ont plus ni policy ni GRANT ;
--   * l'app iOS n'utilise AUCUNE de ces tables (vérifié : aucun appel client).
--
-- Idempotent : DROP POLICY IF EXISTS, REVOKE rejouable, ALTER VIEW sans effet
-- de bord. À appliquer avec `supabase db push` (voir supabase/deploy.sh).

begin;

-- 1. Retirer toutes les policies `anon` posées par 20260731154141.
drop policy if exists "anon read backlog"          on public.content_backlog;
drop policy if exists "anon update backlog"        on public.content_backlog;
drop policy if exists "anon read schedule"         on public.social_schedule;
drop policy if exists "anon insert schedule"       on public.social_schedule;
drop policy if exists "anon update schedule"       on public.social_schedule;
drop policy if exists "anon read slot_performance" on public.slot_performance;
drop policy if exists "anon insert slot_performance" on public.slot_performance;
drop policy if exists "anon update slot_performance" on public.slot_performance;
drop policy if exists "anon read creatives"        on public.creatives;
drop policy if exists "anon insert creatives"      on public.creatives;
drop policy if exists "anon update creatives"      on public.creatives;
drop policy if exists "anon read metrics"          on public.post_metrics;
drop policy if exists "anon insert metrics"        on public.post_metrics;
drop policy if exists "anon read diag"             on public.diag_reports;
drop policy if exists "anon insert diag"           on public.diag_reports;

-- 2. RLS reste active : sans policy, l'accès est refusé (fail closed).
alter table public.content_backlog    enable row level security;
alter table public.social_schedule    enable row level security;
alter table public.slot_performance   enable row level security;
alter table public.creatives          enable row level security;
alter table public.post_metrics       enable row level security;
alter table public.diag_reports       enable row level security;

-- 3. Révoquer les GRANT par défaut de Supabase (anon/authenticated les ont via
--    les default privileges du schéma public, indépendamment des policies).
revoke all on table public.content_backlog,
                    public.social_schedule,
                    public.slot_performance,
                    public.creatives,
                    public.post_metrics,
                    public.diag_reports
  from anon, authenticated;

-- 4. Vues : GRANT révoqué + exécution avec les droits de l'appelant, pour que
--    la RLS des tables sous-jacentes s'applique réellement.
revoke all on table public.v_creative_todo,
                    public.v_publish_media,
                    public.v_slot_leaderboard,
                    public.v_ugc_vs_static
  from anon, authenticated;

do $$
begin
  -- security_invoker n'existe qu'à partir de PostgreSQL 15 (Supabase ≥ 15).
  if current_setting('server_version_num')::int >= 150000 then
    execute 'alter view public.v_creative_todo     set (security_invoker = on)';
    execute 'alter view public.v_publish_media     set (security_invoker = on)';
    execute 'alter view public.v_slot_leaderboard  set (security_invoker = on)';
    execute 'alter view public.v_ugc_vs_static     set (security_invoker = on)';
  else
    raise warning 'security_invoker indisponible (PostgreSQL < 15) : les vues restent protégées par le seul REVOKE';
  end if;
end $$;

-- 5. Le worker n8n doit utiliser la clé service_role (secret côté serveur),
--    jamais la clé anon. Une clé dédiée par pipeline est recommandée.
comment on table public.social_schedule is
  'Écriture réservée au service_role (worker n8n/Blotato). Accès anon/authenticated révoqué le 27/11/2026 — audit H2.';

commit;
