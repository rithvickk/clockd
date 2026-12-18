-- Replace timelapse videos with check-in photos and add workout location.
--
-- Every session has a photo at the start and at the end, taken with the back
-- camera and (on devices that support it) a simultaneous front-camera selfie.
-- Photo paths are set by the app when the photo is taken, before the upload
-- finishes, so a session recorded offline is still valid; the files upload
-- when the device is back online.
--
-- Location is captured at start and end. Exact coordinates are owner-only
-- (session_locations); viewers only see the session's gym_name text.

create type public.checkin_moment as enum ('start', 'end');

-- ---------------------------------------------------------------------------
-- Sessions: drop video fields, add photo fields
-- ---------------------------------------------------------------------------
alter table public.sessions
  drop column video_path,
  drop column thumbnail_path,
  drop column video_duration_ms,
  drop column edit_settings;

alter table public.user_preferences drop column timelapse_frame_interval_seconds;

alter table public.sessions
  add column start_photo_path       text,
  add column start_photo_front_path text,
  add column start_photo_taken_at   timestamptz,
  add column end_photo_path         text,
  add column end_photo_front_path   text,
  add column end_photo_taken_at     timestamptz;

-- Paths must point into this session's own folder: {user_id}/{session_id}/...
alter table public.sessions add constraint sessions_photo_paths_in_session_folder check (
      (start_photo_path       is null or start_photo_path       like user_id::text || '/' || id::text || '/%')
  and (start_photo_front_path is null or start_photo_front_path like user_id::text || '/' || id::text || '/%')
  and (end_photo_path         is null or end_photo_path         like user_id::text || '/' || id::text || '/%')
  and (end_photo_front_path   is null or end_photo_front_path   like user_id::text || '/' || id::text || '/%')
);

-- A session starts with a photo, and ends with one unless the server ended it
-- because it sat paused (nobody was there to take it).
alter table public.sessions add constraint sessions_start_photo_required
  check (start_photo_path is not null and start_photo_taken_at is not null);
alter table public.sessions add constraint sessions_end_photo_required
  check (status <> 'completed'
         or end_reason = 'pause_timeout'
         or (end_photo_path is not null and end_photo_taken_at is not null));
alter table public.sessions add constraint sessions_front_photo_needs_back
  check ((start_photo_front_path is null or start_photo_path is not null)
     and (end_photo_front_path is null or end_photo_path is not null));

grant insert (start_photo_path, start_photo_front_path, start_photo_taken_at,
              end_photo_path, end_photo_front_path, end_photo_taken_at)
  on public.sessions to authenticated;
grant update (start_photo_path, start_photo_front_path, start_photo_taken_at,
              end_photo_path, end_photo_front_path, end_photo_taken_at)
  on public.sessions to authenticated;

-- ---------------------------------------------------------------------------
-- Location (owner-only)
-- ---------------------------------------------------------------------------
create table public.session_locations (
  session_id  uuid not null references public.sessions (id) on delete cascade,
  moment      public.checkin_moment not null,
  user_id     uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  latitude    double precision not null check (latitude between -90 and 90),
  longitude   double precision not null check (longitude between -180 and 180),
  -- Horizontal accuracy in meters, as reported by Core Location.
  accuracy_m  real check (accuracy_m >= 0),
  recorded_at timestamptz not null,
  primary key (session_id, moment)
);
create index session_locations_user on public.session_locations (user_id, recorded_at desc);

alter table public.session_locations enable row level security;
revoke all on public.session_locations from anon, authenticated;
grant select, delete on public.session_locations to authenticated;
grant insert (session_id, moment, latitude, longitude, accuracy_m, recorded_at) on public.session_locations to authenticated;
grant update (latitude, longitude, accuracy_m, recorded_at) on public.session_locations to authenticated;

create policy "Owners read their session locations" on public.session_locations
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Owners record session locations" on public.session_locations
  for insert to authenticated
  with check (user_id = (select auth.uid()) and private.owns_session(session_id));
create policy "Owners update session locations" on public.session_locations
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Owners delete session locations" on public.session_locations
  for delete to authenticated using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- Storage: one private bucket for check-in photos, replacing the video buckets
-- ---------------------------------------------------------------------------
drop policy "Owners upload session media"  on storage.objects;
drop policy "Owners replace session media" on storage.objects;
drop policy "Owners delete session media"  on storage.objects;
drop policy "Viewers read session media"   on storage.objects;

-- Remove the unused video buckets. Newer Storage versions refuse direct deletes
-- from storage tables; if so, leave them (they're empty and have no policies)
-- and delete them from the dashboard.
do $$
begin
  delete from storage.buckets where id in ('timelapses', 'thumbnails')
    and not exists (select 1 from storage.objects o where o.bucket_id = storage.buckets.id);
exception when others then
  raise notice 'Could not delete old video buckets (%); remove them in the dashboard', sqlerrm;
end;
$$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('session-photos', 'session-photos', false, 10485760, array['image/jpeg', 'image/heic'])
on conflict (id) do nothing;

-- Path: session-photos/{user_id}/{session_id}/{start|end}-{back|front}.jpg
create policy "Owners upload session photos" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'session-photos'
    and split_part(name, '/', 1) = (select auth.uid())::text
    and private.owns_session(private.storage_session_id(name))
  );
create policy "Owners replace session photos" on storage.objects
  for update to authenticated
  using (bucket_id = 'session-photos' and split_part(name, '/', 1) = (select auth.uid())::text)
  with check (
    bucket_id = 'session-photos'
    and split_part(name, '/', 1) = (select auth.uid())::text
    and private.owns_session(private.storage_session_id(name))
  );
create policy "Owners delete session photos" on storage.objects
  for delete to authenticated
  using (bucket_id = 'session-photos' and split_part(name, '/', 1) = (select auth.uid())::text);
-- Read: the owner (whole folder, so files of deleted sessions can be cleaned
-- up), and anyone who can see the session.
create policy "Viewers read session photos" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'session-photos'
    and (split_part(name, '/', 1) = (select auth.uid())::text
         or private.can_view_session(private.storage_session_id(name)))
  );
