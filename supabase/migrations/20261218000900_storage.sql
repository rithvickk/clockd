-- Storage buckets and policies.
--
-- Paths:
--   timelapses/{user_id}/{session_id}/{file}.mp4   private; visible like the session
--   thumbnails/{user_id}/{session_id}/{file}.jpg   private; visible like the session
--   avatars/{user_id}/{file}                      public read
--
-- Uploads use resumable (TUS) uploads, which go through the same policies.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('timelapses', 'timelapses', false, 524288000, array['video/mp4', 'video/quicktime']),
  ('thumbnails', 'thumbnails', false, 5242880,   array['image/jpeg']),
  ('avatars',    'avatars',    true,  5242880,   array['image/jpeg', 'image/png', 'image/heic'])
on conflict (id) do nothing;

-- The session id from a `{user_id}/{session_id}/...` path, or null.
create function private.storage_session_id(object_name text)
returns uuid
language plpgsql
immutable
set search_path = ''
as $$
declare
  part text := split_part(object_name, '/', 2);
begin
  if part ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' then
    return part::uuid;
  end if;
  return null;
end;
$$;

revoke all on function private.storage_session_id(text) from public;
grant execute on function private.storage_session_id(text) to authenticated, service_role;

-- Session media: written only into your own folder, for a session you own.
create policy "Owners upload session media" on storage.objects
  for insert to authenticated
  with check (
    bucket_id in ('timelapses', 'thumbnails')
    and split_part(name, '/', 1) = (select auth.uid())::text
    and private.owns_session(private.storage_session_id(name))
  );
create policy "Owners replace session media" on storage.objects
  for update to authenticated
  using (bucket_id in ('timelapses', 'thumbnails') and split_part(name, '/', 1) = (select auth.uid())::text)
  with check (
    bucket_id in ('timelapses', 'thumbnails')
    and split_part(name, '/', 1) = (select auth.uid())::text
    and private.owns_session(private.storage_session_id(name))
  );
create policy "Owners delete session media" on storage.objects
  for delete to authenticated
  using (bucket_id in ('timelapses', 'thumbnails') and split_part(name, '/', 1) = (select auth.uid())::text);
-- Read: the owner (their whole folder, so files of deleted sessions can be
-- cleaned up), and anyone who can see the session.
create policy "Viewers read session media" on storage.objects
  for select to authenticated
  using (
    bucket_id in ('timelapses', 'thumbnails')
    and (split_part(name, '/', 1) = (select auth.uid())::text
         or private.can_view_session(private.storage_session_id(name)))
  );

-- Avatars: public bucket, so reads need no policy; writes only in your folder.
create policy "Users upload their avatar" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and split_part(name, '/', 1) = (select auth.uid())::text);
create policy "Users replace their avatar" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and split_part(name, '/', 1) = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and split_part(name, '/', 1) = (select auth.uid())::text);
create policy "Users delete their avatar" on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and split_part(name, '/', 1) = (select auth.uid())::text);
-- Listing/upsert through the API needs select on your own avatar objects.
create policy "Users read their avatar objects" on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars' and split_part(name, '/', 1) = (select auth.uid())::text);
