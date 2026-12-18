-- Workout sessions, their pauses, tags, and crew sharing; and the privacy rule
-- (private.can_view_session) that every session-related policy goes through.

create table public.sessions (
  id                    uuid primary key default gen_random_uuid(),
  user_id               uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  mode                  public.session_mode not null default 'stopwatch',
  status                public.session_status not null default 'in_progress',
  started_at            timestamptz not null,
  ended_at              timestamptz,
  -- Time actually training, as measured by the phone (excludes pauses).
  active_seconds        integer not null default 0 check (active_seconds >= 0),
  -- Wall-clock length; null while running.
  total_seconds         integer generated always as (
                          case when ended_at is null then null
                               else floor(extract(epoch from (ended_at - started_at)))::integer end
                        ) stored,
  -- IANA time zone of the device when the session started. Streaks and daily
  -- stats bucket the session by its local start date in this zone, so travel
  -- doesn't move past sessions to other days.
  timezone              text not null,
  countdown_seconds     integer check (countdown_seconds between 60 and 86400),
  interval_work_seconds integer check (interval_work_seconds between 5 and 3600),
  interval_rest_seconds integer check (interval_rest_seconds between 0 and 3600),
  interval_rounds       smallint check (interval_rounds between 1 and 100),
  end_reason            public.session_end_reason,
  privacy               public.privacy_level not null,
  title                 text check (char_length(title) <= 100),
  gym_name              text check (char_length(gym_name) <= 100),
  notes                 text check (char_length(notes) <= 5000),
  -- Timelapse (phase 4). Paths are inside the private storage buckets.
  video_path            text check (char_length(video_path) <= 300),
  thumbnail_path        text check (char_length(thumbnail_path) <= 300),
  video_duration_ms     integer check (video_duration_ms >= 0),
  edit_settings         jsonb not null default '{}'::jsonb check (jsonb_typeof(edit_settings) = 'object'),
  -- Last edit time on the device, for offline sync conflict resolution.
  client_updated_at     timestamptz,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),

  check ((status = 'completed') = (ended_at is not null)),
  check (ended_at is null or ended_at >= started_at),
  -- Active time can't exceed wall-clock time (one minute of slack for clock skew).
  check (ended_at is null or active_seconds <= extract(epoch from (ended_at - started_at)) + 60),
  check ((status = 'completed') = (end_reason is not null)),
  check (mode <> 'countdown' or countdown_seconds is not null),
  check (mode <> 'interval' or (interval_work_seconds is not null
                                and interval_rest_seconds is not null
                                and interval_rounds is not null))
);

comment on column public.sessions.active_seconds is 'Training time excluding pauses, reported by the phone.';

-- History and stats: a user's sessions by time.
create index sessions_user_started on public.sessions (user_id, started_at desc);
-- Feed: shared, finished sessions of a set of users, newest first.
create index sessions_feed on public.sessions (user_id, ended_at desc, id)
  where status = 'completed' and privacy <> 'private';
-- At most one running session per user.
create unique index sessions_one_running on public.sessions (user_id)
  where status in ('in_progress', 'paused');

create table public.session_pauses (
  id         uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.sessions (id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  started_at timestamptz not null,
  ended_at   timestamptz,
  reason     public.pause_reason not null default 'manual',
  created_at timestamptz not null default now(),
  check (ended_at is null or ended_at >= started_at)
);
create index session_pauses_session on public.session_pauses (session_id, started_at);

create table public.tags (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  name       text not null check (char_length(trim(name)) between 1 and 30),
  color      text check (color ~ '^#[0-9A-Fa-f]{6}$'),
  created_at timestamptz not null default now()
);
create unique index tags_user_name on public.tags (user_id, lower(name));

create table public.session_tags (
  session_id uuid not null references public.sessions (id) on delete cascade,
  tag_id     uuid not null references public.tags (id) on delete cascade,
  primary key (session_id, tag_id)
);
create index session_tags_tag on public.session_tags (tag_id);

-- Crews a `crew`-privacy session is shared with.
create table public.session_crews (
  session_id uuid not null references public.sessions (id) on delete cascade,
  crew_id    uuid not null references public.crews (id) on delete cascade,
  primary key (session_id, crew_id)
);
create index session_crews_crew on public.session_crews (crew_id, session_id);

-- ---------------------------------------------------------------------------
-- The privacy rule. A viewer can see a session if they own it, or if neither
-- has blocked the other and:
--   * privacy = 'friends' and they are accepted friends, or
--   * privacy = 'crew' and the session is shared with a crew both still belong to.
-- 'private' sessions are visible to their owner only.
-- ---------------------------------------------------------------------------
create function private.can_view_session_row(
  p_session_id uuid, p_owner uuid, p_privacy public.privacy_level, p_viewer uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_viewer is not null and (
    p_owner = p_viewer
    or (
      p_privacy <> 'private'
      and not private.is_blocked(p_owner, p_viewer)
      and (
        (p_privacy = 'friends' and private.are_friends(p_owner, p_viewer))
        or (p_privacy = 'crew' and exists (
          select 1
          from public.session_crews sc
          join public.crew_members viewer_m on viewer_m.crew_id = sc.crew_id and viewer_m.user_id = p_viewer
          join public.crew_members owner_m  on owner_m.crew_id  = sc.crew_id and owner_m.user_id  = p_owner
          where sc.session_id = p_session_id
        ))
      )
    )
  );
$$;

create function private.can_view_session(p_session_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select private.can_view_session_row(s.id, s.user_id, s.privacy, auth.uid())
    from public.sessions s where s.id = p_session_id
  ), false);
$$;

create function private.owns_session(p_session_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.sessions where id = p_session_id and user_id = auth.uid());
$$;

revoke all on function private.can_view_session_row(uuid, uuid, public.privacy_level, uuid),
  private.can_view_session(uuid), private.owns_session(uuid) from public;
grant execute on function private.can_view_session_row(uuid, uuid, public.privacy_level, uuid),
  private.can_view_session(uuid), private.owns_session(uuid) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------------
create function private.prepare_session()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  prefs public.user_preferences;
begin
  if tg_op = 'INSERT' then
    select * into prefs from public.user_preferences where user_id = new.user_id;
    new.privacy  := coalesce(new.privacy, prefs.default_privacy, 'friends');
    new.timezone := coalesce(new.timezone, prefs.timezone, 'UTC');
  elsif old.status = 'completed' and new.status <> 'completed' then
    raise exception 'A completed session cannot be reopened' using errcode = '22023';
  end if;
  if new.timezone is distinct from (case when tg_op = 'UPDATE' then old.timezone end)
     and not private.is_valid_timezone(new.timezone) then
    raise exception 'Unknown time zone "%"', new.timezone using errcode = '22023';
  end if;
  return new;
end;
$$;

create trigger sessions_prepare before insert or update on public.sessions
  for each row execute function private.prepare_session();
create trigger sessions_updated_at before update on public.sessions
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- Grants and RLS
-- ---------------------------------------------------------------------------
alter table public.sessions       enable row level security;
alter table public.session_pauses enable row level security;
alter table public.tags           enable row level security;
alter table public.session_tags   enable row level security;
alter table public.session_crews  enable row level security;

revoke all on public.sessions, public.session_pauses, public.tags, public.session_tags, public.session_crews
  from anon, authenticated;

grant select, delete on public.sessions to authenticated;
grant insert (id, mode, status, started_at, ended_at, active_seconds, timezone, countdown_seconds,
              interval_work_seconds, interval_rest_seconds, interval_rounds, end_reason, privacy,
              title, gym_name, notes, client_updated_at)
  on public.sessions to authenticated;
grant update (mode, status, started_at, ended_at, active_seconds, timezone, countdown_seconds,
              interval_work_seconds, interval_rest_seconds, interval_rounds, end_reason, privacy,
              title, gym_name, notes, video_path, thumbnail_path, video_duration_ms, edit_settings,
              client_updated_at)
  on public.sessions to authenticated;

grant select, delete on public.session_pauses to authenticated;
grant insert (id, session_id, started_at, ended_at, reason) on public.session_pauses to authenticated;
grant update (ended_at) on public.session_pauses to authenticated;

grant select, delete on public.tags to authenticated;
grant insert (id, name, color) on public.tags to authenticated;
grant update (name, color) on public.tags to authenticated;

grant select, insert, delete on public.session_tags to authenticated;
grant select, insert, delete on public.session_crews to authenticated;

-- Sessions
create policy "Read sessions you're allowed to see" on public.sessions
  for select to authenticated
  using (private.can_view_session_row(id, user_id, privacy, (select auth.uid())));
create policy "Users create their own sessions" on public.sessions
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "Users edit their own sessions" on public.sessions
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Users delete their own sessions" on public.sessions
  for delete to authenticated using (user_id = (select auth.uid()));

-- Pauses are owner-only detail.
create policy "Owners read pauses" on public.session_pauses
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Owners add pauses" on public.session_pauses
  for insert to authenticated
  with check (user_id = (select auth.uid()) and private.owns_session(session_id));
create policy "Owners end pauses" on public.session_pauses
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Owners delete pauses" on public.session_pauses
  for delete to authenticated using (user_id = (select auth.uid()));

-- Tags: yours, plus tags on sessions you can see (so the feed can label them).
create policy "Read own tags and tags on visible sessions" on public.tags
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or exists (select 1 from public.session_tags st
               where st.tag_id = tags.id and private.can_view_session(st.session_id))
  );
create policy "Users create tags" on public.tags
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "Users edit their tags" on public.tags
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Users delete their tags" on public.tags
  for delete to authenticated using (user_id = (select auth.uid()));

create policy "Read tags of visible sessions" on public.session_tags
  for select to authenticated using (private.can_view_session(session_id));
create policy "Owners tag their sessions with their tags" on public.session_tags
  for insert to authenticated
  with check (
    private.owns_session(session_id)
    and exists (select 1 from public.tags t where t.id = tag_id and t.user_id = (select auth.uid()))
  );
create policy "Owners untag their sessions" on public.session_tags
  for delete to authenticated using (private.owns_session(session_id));

-- Crew sharing
create policy "Owners and crew members read shares" on public.session_crews
  for select to authenticated
  using (private.owns_session(session_id)
         or (private.is_crew_member(crew_id, (select auth.uid())) and private.can_view_session(session_id)));
create policy "Owners share with their own crews" on public.session_crews
  for insert to authenticated
  with check (private.owns_session(session_id) and private.is_crew_member(crew_id, (select auth.uid())));
create policy "Owners unshare" on public.session_crews
  for delete to authenticated using (private.owns_session(session_id));
