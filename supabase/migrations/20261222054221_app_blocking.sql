-- App blocking during workouts (Screen Time on the phone).
--
-- Preferences (owner-only, like the rest of user_preferences):
--   block_apps_during_workouts: shield the user's chosen apps while a session runs.
--   allow_unlock_anyway:        let the user get past the shield mid-workout.
-- The chosen apps themselves stay on the device (Screen Time tokens are opaque
-- and device-bound), so they aren't stored here.
--
-- Per session (visible to whoever can see the session, under its privacy):
--   apps_blocked: apps were blocked during this session.
--   unlock_count: how many times the user unlocked anyway.

alter table public.user_preferences
  add column block_apps_during_workouts boolean not null default false,
  add column allow_unlock_anyway        boolean not null default true;

grant update (block_apps_during_workouts, allow_unlock_anyway)
  on public.user_preferences to authenticated;

alter table public.sessions
  add column apps_blocked boolean not null default false,
  add column unlock_count integer not null default 0 check (unlock_count >= 0);

-- Writable by the owner (the existing update policy limits writes to the owner).
-- Readable through the existing select policy, i.e. private.can_view_session_row.
grant insert (apps_blocked, unlock_count) on public.sessions to authenticated;
grant update (apps_blocked, unlock_count) on public.sessions to authenticated;
