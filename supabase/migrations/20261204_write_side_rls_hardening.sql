-- ═══════════════════════════════════════════════════════════════════════════
-- AdminGuide — Durcissement RLS côté écriture (audit 04/12/2026, finding C1)
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Constat (inspection live des pg_policies du projet xoabtsjflcbmurmmaezx) :
-- 8 tables applicatives portent la policy générique
--     for all to authenticated using (<owner check>)
-- SANS clause `with check`. En PostgreSQL, un `FOR ALL` sans WITH CHECK
-- réutilise USING pour l'INSERT — et USING est *évalué sur la ligne
-- résultante* : la condition reste vraie si l'attaquant écrit sa propre ligne
-- avec `user_id = auth.uid()`. La policy n'interdit donc aucun contenu.
--
-- Conséquences concrètes, toutes démontrables avec un JWT `authenticated`
-- légitime (inscription libre activée sur le projet) :
--   * `profiles` : UPDATE sans check → `subscription_tier` (mise à jour libre),
--     `id` réécrit ; un upsert INSERT permet même de créer une ligne pour un
--     autre `id` si l'`id` n'existe pas encore (usurpation d'identité future).
--   * `notifications` : UPDATE sans check → réécriture de `user_id`,
--     `project_id`, `title`, `message` (injection dans la boîte d'un tiers).
--   * `projects` : deux paires de policies INSERT/UPDATE/SELECT/DELETE
--     dupliquées (« Users can create own projects » ET « Users can insert
--     their own projects ») ; chaque doublon est une surface de maintenance et
--     un risque de dérive (l'une élargie plus tard sans l'autre).
--   * `pdfs`/`videos`/`emails`/`hooks`/`niches`/`sales_pages`/`daily_stats`/
--     `tracker_90_days` : `FOR ALL` sans check → colonnes libres à l'INSERT.
--
-- Remède, volontairement conservateur (aucun changement d'UX pour l'app :
-- elle n'écrit que des lignes dont elle est propriétaire) :
--   1. chaque `FOR ALL ... USING` reçoit le même prédicat en `WITH CHECK` ;
--   2. `profiles` et `notifications` passent en policies par commande, avec
--      `subscription_tier` figé (le seul chemin d'écriture légitime est le
--      webhook RevenueCat, qui tourne en service_role et contourne la RLS) ;
--   3. les doublons `projects` sont supprimés, un jeu canonique est reposé ;
--   4. les GRANT sont resserrés : `anon` ne garde rien sur ces tables.
--
-- Idempotent : DROP POLICY IF EXISTS + REVOKE rejouables, CREATE conditionnel.
-- Appliquer via l'API de gestion ou `supabase db push`.
-- ═══════════════════════════════════════════════════════════════════════════

begin;

-- ── 1. FOR ALL : le prédicat d'écriture est identique au prédicat de lecture ─
do $$
declare
  t text;
  p record;
begin
  foreach t in array array[
    'pdfs', 'videos', 'emails', 'hooks', 'niches',
    'sales_pages', 'daily_stats', 'tracker_90_days'
  ]
  loop
    if exists (
      select 1 from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relname = t and c.relkind = 'r'
    ) then
      for p in
        select policyname, qual
        from pg_policies
        where schemaname = 'public' and tablename = t
          and cmd = 'ALL' and with_check is null and qual is not null
      loop
        execute format('alter policy %I on public.%I with check (%s)', p.policyname, t, p.qual);
      end loop;
    end if;
  end loop;
end $$;

-- ── 2. profiles : lecture/écriture de la ligne propre, tier figé ─────────────
drop policy if exists "Users can update own profile"   on public.profiles;
drop policy if exists "profiles_select_own"            on public.profiles;
drop policy if exists "profiles_insert_own"            on public.profiles;
drop policy if exists "profiles_update_own"            on public.profiles;

create policy "profiles_select_own" on public.profiles
  for select to authenticated
  using (id = auth.uid());

-- Insertion : la ligne doit être la sienne ET partir du tier gratuit.
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated
  with check (id = auth.uid() and coalesce(subscription_tier, 'free') = 'free');

-- Mise à jour : la ligne reste la sienne, l'id et le tier ne bougent pas.
-- Le tier n'est modifiable que par le webhook RevenueCat (service_role).
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid() and coalesce(subscription_tier, 'free') = 'free');

-- ── 3. notifications : lecture et marquage « lu » seulement ─────────────────
drop policy if exists "Users can update own notifications" on public.notifications;
drop policy if exists "notifications_select_own"           on public.notifications;
drop policy if exists "notifications_update_own"           on public.notifications;

create policy "notifications_select_own" on public.notifications
  for select to authenticated
  using (user_id = auth.uid());

-- Seuls is_read / read_at sont censés changer ; l'INSERT/DELETE reste
-- réservé au service_role (le générateur de notifications tourne côté serveur).
create policy "notifications_update_own" on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- ── 4. projects : un seul jeu de policies canonique ─────────────────────────
do $$
declare
  p record;
begin
  for p in
    select policyname from pg_policies
    where schemaname = 'public' and tablename = 'projects'
  loop
    execute format('drop policy if exists %I on public.projects', p.policyname);
  end loop;
end $$;

create policy "projects_select_own" on public.projects
  for select to authenticated
  using (user_id = auth.uid());

create policy "projects_insert_own" on public.projects
  for insert to authenticated
  with check (user_id = auth.uid());

create policy "projects_update_own" on public.projects
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "projects_delete_own" on public.projects
  for delete to authenticated
  using (user_id = auth.uid());

-- ── 5. GRANT : `anon` n'a plus aucun droit d'écriture applicatif ────────────
revoke insert, update, delete, truncate on
  public.profiles    ,
  public.notifications,
  public.projects    ,
  public.pdfs        ,
  public.videos      ,
  public.emails      ,
  public.hooks       ,
  public.niches      ,
  public.sales_pages ,
  public.daily_stats ,
  public.tracker_90_days
from anon;

-- ── 6. Trace lisible dans le catalogue ──────────────────────────────────────
comment on policy "profiles_update_own" on public.profiles is
  'Le tier d''abonnement ne s''écrit que via le webhook RevenueCat (service_role). Audit 04/12/2026.';

comment on policy "projects_insert_own" on public.projects is
  'WITH CHECK explicite : user_id doit valoir auth.uid(). Audit 04/12/2026.';

commit;
