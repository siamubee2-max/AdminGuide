-- ═══════════════════════════════════════════════════════════════════════════
-- AdminGuide — Durcissement des fonctions SECURITY DEFINER (audit 04/12/2026)
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Deux défauts distincts sur les fonctions à privilèges élevés :
--
-- 1. `handle_new_user()` n'épingle pas de `search_path`. Déclenchée par
--    auth.users à chaque inscription, elle tourne en SECURITY DEFINER, donc
--    avec les droits du propriétaire (postgres). Un `search_path` non figé y
--    est le vecteur classique d'élévation de privilège par fonction piégée :
--    si un rôle peut créer un objet dans un schéma présent dans le search_path,
--    l'appel résout vers cet objet. Correctif : `SET search_path = ''` et
--    références pleinement qualifiées (impossible de détourner pg_catalog).
--    La fonction devient aussi tolerante au trigger (email NULL possible pour
--    l'auth par téléphone / anonyme).
--
-- 2. `is_premium(p_uid uuid)` accepte un uid arbitraire : n'importe quel
--    utilisateur authentifié pouvait sonder si un tiers est abonné (fuite
--    d'information commerciale). Elle est appelée en interne par
--    `consume_scan()` et `scan_remaining()`, qui l'exécutent en SECURITY
--    DEFINER — donc avec les droits du propriétaire : révoquer son exec à
--    `authenticated` ne casse pas ces appelants.
--
--    `prune_app_attest_challenges()` est du même ordre : maintenance interne,
--    aucun client n'a à l'appeler.
--
-- Idempotent : CREATE OR REPLACE + REVOKE rejouables.
-- ═══════════════════════════════════════════════════════════════════════════

begin;

-- ── 1. handle_new_user : search_path vide + qualification complète ──────────
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    new.email,
    nullif(new.raw_user_meta_data ->> 'full_name', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$function$;

-- ── 2. is_premium : plus de sondage de tiers ───────────────────────────────
revoke all on function public.is_premium(uuid) from public, anon, authenticated;
grant execute on function public.is_premium(uuid) to service_role;

-- `consume_scan` / `scan_remaining` sont SECURITY DEFINER et appartiennent au
-- propriétaire : ils appellent is_premium avec ses droits, le REVOKE n'a donc
-- aucun impact sur eux. On s'assure simplement qu'ils restent disponibles.
grant execute on function public.consume_scan()      to authenticated;
grant execute on function public.scan_remaining()    to authenticated;

-- ── 3. Maintenance interne : service_role uniquement ───────────────────────
revoke all on function public.prune_app_attest_challenges() from public, anon, authenticated;
grant execute on function public.prune_app_attest_challenges() to service_role;

commit;
