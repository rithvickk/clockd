-- Keep workout timing trustworthy for streaks, stats, and leaderboards, and
-- make sure a lost phone can't leave a session running forever.
--
-- 1. A completed session's timing is final. Updates to started_at, ended_at,
--    active_seconds, end_reason, timezone, and the mode settings are ignored
--    (the old values are kept, with no error, so a late sync never fails).
--    Title, notes, privacy, gym name, and photos stay editable.
-- 2. Times can't be in the future (one hour of slack for clock skew): 23514.
-- 3. Abandoned sessions: a session still running or paused 12 hours after it
--    started, with no update for 12 hours, is completed by the server with
--    end_reason 'abandoned' and no end photo. Without this, a phone that died
--    mid-workout (or a deleted app) blocked the user from ever starting
--    another session (one running session per user).

-- ---------------------------------------------------------------------------
-- 1 and 2: the session trigger
-- ---------------------------------------------------------------------------
create or replace function private.prepare_session()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  prefs public.user_preferences;
  slack constant interval := interval '1 hour';
begin
  if tg_op = 'INSERT' then
    select * into prefs from public.user_preferences where user_id = new.user_id;
    new.privacy  := coalesce(new.privacy, prefs.default_privacy, 'friends');
    new.timezone := coalesce(new.timezone, prefs.timezone, 'UTC');
  elsif old.status = 'completed' then
    if new.status <> 'completed' then
      raise exception 'A completed session cannot be reopened' using errcode = '22023';
    end if;
    -- A finished workout's timing is final.
    new.started_at            := old.started_at;
    new.ended_at              := old.ended_at;
    new.active_seconds        := old.active_seconds;
    new.end_reason            := old.end_reason;
    new.timezone              := old.timezone;
    new.mode                  := old.mode;
    new.countdown_seconds     := old.countdown_seconds;
    new.interval_work_seconds := old.interval_work_seconds;
    new.interval_rest_seconds := old.interval_rest_seconds;
    new.interval_rounds       := old.interval_rounds;
  end if;

  if new.started_at is distinct from (case when tg_op = 'UPDATE' then old.started_at end)
     and new.started_at > now() + slack then
    raise exception 'started_at is in the future' using errcode = '23514';
  end if;
  if new.ended_at is distinct from (case when tg_op = 'UPDATE' then old.ended_at end)
     and new.ended_at > now() + slack then
    raise exception 'ended_at is in the future' using errcode = '23514';
  end if;

  if new.timezone is distinct from (case when tg_op = 'UPDATE' then old.timezone end)
     and not private.is_valid_timezone(new.timezone) then
    raise exception 'Unknown time zone "%"', new.timezone using errcode = '22023';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 3: abandoned sessions
-- ---------------------------------------------------------------------------
alter table public.sessions drop constraint sessions_end_photo_required;
alter table public.sessions add constraint sessions_end_photo_required
  check (status <> 'completed'
         or end_reason in ('pause_timeout', 'abandoned')
         or (end_photo_path is not null and end_photo_taken_at is not null));

-- Ends at the last moment the server heard about the session (its last update,
-- or its start), since nothing after that is known. Active time is capped to
-- fit, and any open pause is closed at the end.
create function private.end_abandoned_sessions(p_after interval default interval '12 hours')
returns integer
language plpgsql
set search_path = ''
as $$
declare
  ended_count integer;
begin
  with ended as (
    update public.sessions s
    set status         = 'completed',
        ended_at       = least(greatest(s.started_at, s.updated_at), now()),
        end_reason     = 'abandoned',
        active_seconds = least(s.active_seconds,
                               floor(extract(epoch from (least(greatest(s.started_at, s.updated_at), now())
                                                         - s.started_at)))::integer)
    where s.status in ('in_progress', 'paused')
      and s.started_at < now() - p_after
      and s.updated_at < now() - p_after
    returning s.id, s.ended_at
  ),
  closed as (
    update public.session_pauses p
    set ended_at = greatest(p.started_at, e.ended_at)
    from ended e
    where p.session_id = e.id and p.ended_at is null
    returning p.id
  )
  select count(*) into ended_count from ended;

  return ended_count;
end;
$$;

comment on function private.end_abandoned_sessions(interval) is
  'Completes sessions left running or paused with no update for p_after (end_reason abandoned). Run by pg_cron.';

revoke all on function private.end_abandoned_sessions(interval) from public, anon, authenticated;

create index sessions_running on public.sessions (started_at) where status in ('in_progress', 'paused');

select cron.schedule(
  'end-abandoned-sessions',
  '*/15 * * * *',
  'select private.end_abandoned_sessions()'
);
