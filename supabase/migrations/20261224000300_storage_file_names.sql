-- Uploads only at the exact paths the app uses, so an account can't fill the
-- buckets with arbitrary files:
--   session-photos/{user_id}/{session_id}/{start|end}-{back|front}.jpg  (at most 4 per session)
--   avatars/{user_id}/avatar.jpg                                         (one per user)
-- Reads and deletes are unchanged (owners can still clean up old files).

create function private.is_session_photo_path(object_name text, p_user uuid)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select split_part(object_name, '/', 1) = p_user::text
     and split_part(object_name, '/', 2) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     and split_part(object_name, '/', 3) in ('start-back.jpg', 'start-front.jpg', 'end-back.jpg', 'end-front.jpg')
     and split_part(object_name, '/', 4) = '';
$$;

revoke all on function private.is_session_photo_path(text, uuid) from public, anon;
grant execute on function private.is_session_photo_path(text, uuid) to authenticated, service_role;

drop policy "Owners upload session photos" on storage.objects;
drop policy "Owners replace session photos" on storage.objects;
drop policy "Users upload their avatar" on storage.objects;
drop policy "Users replace their avatar" on storage.objects;

create policy "Owners upload session photos" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'session-photos'
    and private.is_session_photo_path(name, (select auth.uid()))
    and private.owns_session(private.storage_session_id(name))
  );
create policy "Owners replace session photos" on storage.objects
  for update to authenticated
  using (bucket_id = 'session-photos' and split_part(name, '/', 1) = (select auth.uid())::text)
  with check (
    bucket_id = 'session-photos'
    and private.is_session_photo_path(name, (select auth.uid()))
    and private.owns_session(private.storage_session_id(name))
  );

create policy "Users upload their avatar" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg');
create policy "Users replace their avatar" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and split_part(name, '/', 1) = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg');
