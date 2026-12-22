-- Auto-end sessions left paused for more than 20 minutes.
--
-- The phone does this itself when it comes back (on resume, on launch, or from
-- a local notification). This job covers phones that never come back: every
-- minute it completes each session that has been paused too long, as if the
-- workout ended the moment the pause started:
--   status = 'completed', ended_at = start of the open pause,
--   end_reason = 'pause_timeout' (so no end photo is required),
--   and the open pause is closed at that same moment.

create function private.auto_end_paused_sessions(p_timeout interval default interval '20 minutes')
returns integer
language plpgsql
set search_path = ''
as $$
declare
  ended_count integer;
begin
  with latest_open_pause as (
    -- The most recent open pause of each paused session. (Normally there is
    -- exactly one; if a sync glitch left several open, the latest one counts.)
    select distinct on (p.session_id) p.session_id, p.started_at
    from public.session_pauses p
    join public.sessions s on s.id = p.session_id
    where s.status = 'paused' and p.ended_at is null
    order by p.session_id, p.started_at desc
  ),
  ended as (
    update public.sessions s
    set status         = 'completed',
        ended_at       = greatest(l.started_at, s.started_at),
        end_reason     = 'pause_timeout',
        -- Training stopped when the pause began.
        active_seconds = least(s.active_seconds,
                               floor(extract(epoch from (greatest(l.started_at, s.started_at) - s.started_at)))::integer)
    from latest_open_pause l
    where s.id = l.session_id
      and s.status = 'paused'
      and l.started_at < now() - p_timeout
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

comment on function private.auto_end_paused_sessions(interval) is
  'Completes sessions paused longer than p_timeout (end_reason pause_timeout). Run every minute by pg_cron.';

-- Only the scheduler (postgres) runs it; clients can't reach the private schema anyway.
revoke all on function private.auto_end_paused_sessions(interval) from public, authenticated, anon;

-- Find paused sessions quickly without scanning every session.
create index sessions_paused on public.sessions (id) where status = 'paused';
create index session_pauses_open on public.session_pauses (session_id, started_at desc) where ended_at is null;

-- pg_cron is available on Supabase (hosted and local). The Docker-free test
-- runner (tools/db-test) has no pg_cron and provides a stand-in `cron` schema.
do $$
begin
  if exists (select 1 from pg_catalog.pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron with schema pg_catalog;
  end if;
end;
$$;

-- Scheduling by name replaces any existing job with the same name.
select cron.schedule(
  'auto-end-paused-sessions',
  '* * * * *',
  'select private.auto_end_paused_sessions()'
);
