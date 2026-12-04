-- Durcissement Storage — policies (le volet bucket est appliqué via l'API).
--
-- Constat : `pdfs`, `thumbnails` et `videos` étaient `public = true` sans
-- `file_size_limit` ni allowlist MIME, et toute personne authentifiée pouvait
-- écrire dans n'importe quel chemin (aucun contrôle sur le préfixe
-- `<auth.uid()>/`), donc lire ensuite via l'URL publique.
--
-- État appliqué en production :
--   * buckets passés en `public = false`, `file_size_limit = 26214400` (25 MiB)
--     et allowlist MIME par bucket. Le propriétaire de `storage.buckets` est
--     `supabase_storage_admin` : le changement passe par l'API Storage
--     (PUT /storage/v1/bucket/<id> avec la clé service_role), pas par SQL.
--   * policies remplacées ci-dessous : lecture/écriture limitées au préfixe
--     `<auth.uid()>/`. L'app n'utilise pas Storage aujourd'hui ; si elle s'en
--     sert, la lecture passe par des URLs signées.
--
-- `storage.objects` appartient à `supabase_storage_admin` : ce fichier doit
-- être appliqué avec un rôle habilité (dashboard SQL editor en role
-- `supabase_admin`, ou `supabase db push`), pas avec le rôle `postgres` du
-- management API (erreur 42501).

-- Les policies génériques historiques laissaient écrire n'importe où.
drop policy if exists "Auth users upload pdfs" on storage.objects;
drop policy if exists "Auth users upload thumbnails" on storage.objects;
drop policy if exists "Auth users upload videos" on storage.objects;

-- Lecture : plus de lecture publique, chacun ne lit que son propre préfixe.
drop policy if exists "Public read pdfs" on storage.objects;
drop policy if exists "Public read thumbnails" on storage.objects;
drop policy if exists "Public read videos" on storage.objects;

do $$
declare
  b text;
begin
  foreach b in array array['pdfs', 'thumbnails', 'videos'] loop
    execute format('drop policy if exists %I on storage.objects', 'Owner read ' || b);
    execute format(
      'create policy %I on storage.objects for select to authenticated '
      'using (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text)',
      'Owner read ' || b, b
    );

    execute format('drop policy if exists %I on storage.objects', 'Owner write ' || b);
    execute format(
      'create policy %I on storage.objects for insert to authenticated '
      'with check (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text)',
      'Owner write ' || b, b
    );

    execute format('drop policy if exists %I on storage.objects', 'Owner update ' || b);
    execute format(
      'create policy %I on storage.objects for update to authenticated '
      'using (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text) '
      'with check (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text)',
      'Owner update ' || b, b, b
    );

    execute format('drop policy if exists %I on storage.objects', 'Owner delete ' || b);
    execute format(
      'create policy %I on storage.objects for delete to authenticated '
      'using (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text)',
      'Owner delete ' || b, b
    );
  end loop;
end
$$;
