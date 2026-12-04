-- ═══════════════════════════════════════════════════════════════════════════
-- AdminGuide — Moindre privilège sur les tables sensibles (audit 04/12/2026)
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Constat : Supabase accorde par défaut ALL sur les tables du schéma `public`
-- aux rôles `anon` et `authenticated`. Sur les tables sensibles cette surface
-- est inutile (aucune policy d'écriture n'existe) mais reste accordée — tout
-- oubli de policy future devient donc immédiatement exploitable, et
-- `TRUNCATE` n'est de surcroît pas soumis à la RLS.
--
--   * premium_entitlements  : source de vérité des abonnements. Lecture seule
--                             pour l'utilisateur ; écriture par le webhook
--                             RevenueCat (service_role, hors RLS).
--   * scan_usage            : quota de scans. Lecture seule pour l'utilisateur ;
--                             incréments par l'Edge Function (service_role).
--   * app_attest_keys /     : état App Attest. Aucun accès client possible :
--     app_attest_challenges   la vérification tourne côté Edge Function.
--
-- Remède : retirer INSERT/UPDATE/DELETE/TRUNCATE (et tout accès pour `anon`)
-- en laissant la RLS active. `service_role` conserve ses droits.
-- ───────────────────────────────────────────────────────────────────────────

begin;

revoke insert, update, delete, truncate on
  public.premium_entitlements,
  public.scan_usage
from anon, authenticated;

revoke all on
  public.app_attest_keys,
  public.app_attest_challenges
from anon, authenticated;

commit;
