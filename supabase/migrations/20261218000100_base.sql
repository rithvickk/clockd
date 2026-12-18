-- Clockd: shared types and helpers.
--
-- Conventions
-- * Every table in `public` has RLS enabled and explicit grants. `anon` gets nothing:
--   every feature requires a signed-in user.
-- * Helper functions used by RLS policies live in the `private` schema, which is not
--   exposed through the Data API, so clients can't call them to probe relationships.
-- * Ids are UUIDs that the app may generate itself, so rows created offline can be
--   upserted idempotently when the device syncs.

create schema if not exists private;
grant usage on schema private to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type public.privacy_level      as enum ('private', 'friends', 'crew');
create type public.session_mode       as enum ('stopwatch', 'countdown', 'interval');
create type public.session_status     as enum ('in_progress', 'paused', 'completed');
create type public.session_end_reason as enum ('user', 'pause_timeout', 'countdown_complete', 'intervals_complete');
create type public.pause_reason       as enum ('manual', 'backgrounded');
create type public.weight_unit        as enum ('kg', 'lb');
create type public.muscle_group       as enum (
  'chest', 'back', 'shoulders', 'biceps', 'triceps', 'forearms', 'core',
  'quads', 'hamstrings', 'glutes', 'calves', 'full_body', 'cardio'
);
create type public.equipment_type     as enum (
  'barbell', 'dumbbell', 'machine', 'cable', 'bodyweight', 'kettlebell', 'band', 'other'
);
create type public.pr_kind            as enum ('heaviest_for_reps', 'estimated_1rm');
create type public.friendship_status  as enum ('pending', 'accepted');
create type public.crew_role          as enum ('owner', 'member');
create type public.apns_environment   as enum ('sandbox', 'production');

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create function private.is_valid_timezone(tz text)
returns boolean
language sql
stable
set search_path = ''
as $$
  select tz is not null and exists (select 1 from pg_catalog.pg_timezone_names where name = tz);
$$;

-- Random 8-character code from an alphabet without look-alike characters (no 0/O, 1/I/L).
create function private.random_code(len int default 8)
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  bytes bytea := pg_catalog.uuid_send(gen_random_uuid()) || pg_catalog.uuid_send(gen_random_uuid());
  result text := '';
begin
  for i in 0 .. len - 1 loop
    result := result || substr(alphabet, (get_byte(bytes, i) % length(alphabet)) + 1, 1);
  end loop;
  return result;
end;
$$;

revoke all on all functions in schema private from public;
grant execute on function private.is_valid_timezone(text) to authenticated, service_role;
-- Used as a column default (crew invite codes), so it runs as the inserting user.
grant execute on function private.random_code(int) to authenticated, service_role;
