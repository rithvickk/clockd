-- Profiles (public to signed-in users), private preferences, and notification settings.
-- All three rows are created automatically when a user signs up.

create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  -- Null until the user picks one during onboarding. Stored lowercase.
  username     text unique
               check (username ~ '^[a-z0-9_.]{3,20}$'),
  display_name text check (char_length(display_name) between 1 and 50),
  avatar_path  text check (char_length(avatar_path) <= 300),
  home_gym     text check (char_length(home_gym) <= 100),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

comment on table public.profiles is 'Public profile, visible to every signed-in user except across a block.';

create trigger profiles_updated_at before update on public.profiles
  for each row execute function private.set_updated_at();

-- Owner-only settings, kept out of `profiles` so they are never exposed to others.
create table public.user_preferences (
  user_id                          uuid primary key references public.profiles (id) on delete cascade,
  -- IANA name, e.g. 'America/New_York'. Updated by the app when the device time zone changes.
  timezone                         text not null default 'UTC',
  weight_unit                      public.weight_unit not null default 'lb',
  default_privacy                  public.privacy_level not null default 'friends',
  -- Streak rule: a week is met with `weekly_goal_sessions` sessions of at least
  -- `streak_min_active_minutes` active minutes each.
  weekly_goal_sessions             smallint not null default 3 check (weekly_goal_sessions between 1 and 7),
  streak_min_active_minutes        smallint not null default 30 check (streak_min_active_minutes between 5 and 240),
  rest_timer_default_seconds       smallint not null default 90 check (rest_timer_default_seconds between 10 and 900),
  timelapse_frame_interval_seconds smallint not null default 2 check (timelapse_frame_interval_seconds between 1 and 60),
  updated_at                       timestamptz not null default now()
);

create table public.notification_settings (
  user_id                uuid primary key references public.profiles (id) on delete cascade,
  friend_requests        boolean not null default true,
  kudos                  boolean not null default true,
  comments               boolean not null default true,
  messages               boolean not null default true,
  nudges                 boolean not null default true,
  friend_started_workout boolean not null default true,
  streak_reminder        boolean not null default true,
  updated_at             timestamptz not null default now()
);

create function private.validate_timezone()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not private.is_valid_timezone(new.timezone) then
    raise exception 'Unknown time zone "%"', new.timezone using errcode = '22023';
  end if;
  return new;
end;
$$;

create trigger user_preferences_timezone before insert or update of timezone on public.user_preferences
  for each row execute function private.validate_timezone();
create trigger user_preferences_updated_at before update on public.user_preferences
  for each row execute function private.set_updated_at();
create trigger notification_settings_updated_at before update on public.notification_settings
  for each row execute function private.set_updated_at();

-- On sign-up (Apple or magic link), create the user's rows. Apple only sends the
-- name on the first sign-in; the app passes it as `full_name` metadata.
create function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  name text := nullif(trim(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', '')), '');
  tz   text := new.raw_user_meta_data ->> 'timezone';
begin
  insert into public.profiles (id, display_name) values (new.id, left(name, 50));
  insert into public.user_preferences (user_id, timezone)
    values (new.id, case when private.is_valid_timezone(tz) then tz else 'UTC' end);
  insert into public.notification_settings (user_id) values (new.id);
  return new;
end;
$$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

-- ---------------------------------------------------------------------------
-- Grants and RLS. Policies that depend on blocks are added in the social migration.
-- ---------------------------------------------------------------------------
alter table public.profiles              enable row level security;
alter table public.user_preferences      enable row level security;
alter table public.notification_settings enable row level security;

revoke all on public.profiles, public.user_preferences, public.notification_settings from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (username, display_name, avatar_path, home_gym) on public.profiles to authenticated;

grant select on public.user_preferences to authenticated;
grant update (timezone, weight_unit, default_privacy, weekly_goal_sessions, streak_min_active_minutes,
              rest_timer_default_seconds, timelapse_frame_interval_seconds)
  on public.user_preferences to authenticated;

grant select on public.notification_settings to authenticated;
grant update (friend_requests, kudos, comments, messages, nudges, friend_started_workout, streak_reminder)
  on public.notification_settings to authenticated;

create policy "Users update their own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy "Users read their own preferences" on public.user_preferences
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Users update their own preferences" on public.user_preferences
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "Users read their own notification settings" on public.notification_settings
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Users update their own notification settings" on public.notification_settings
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
