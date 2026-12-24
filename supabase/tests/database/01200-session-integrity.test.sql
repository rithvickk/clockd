-- Session integrity: final timing after completion, no future times, abandoned
-- sessions, and exact storage file names.
--
-- alice: a completed session (timing frozen) and a running one (still editable)
-- bob:   running, started 14h ago, last update 13h ago        -> abandoned
-- cara:  paused, no open pause on the server, 13h old          -> abandoned
-- dan:   running, started 14h ago, but updated 1h ago          -> untouched
-- erin:  running, started 2h ago                               -> untouched
-- gina:  running 13h old with an open pause                    -> abandoned, pause closed
begin;
select plan(32);

select tests.create_user(n) from unnest(array['alice', 'bob', 'cara', 'dan', 'erin', 'gina']) n;

create function tests.sid(label text) returns uuid language sql immutable as $$
  select case label
    when 'alice done' then 'a0000000-0000-4000-8000-000000000001'::uuid
    when 'alice live' then 'a0000000-0000-4000-8000-000000000002'::uuid
    when 'bob'        then 'a0000000-0000-4000-8000-000000000003'::uuid
    when 'cara'       then 'a0000000-0000-4000-8000-000000000004'::uuid
    when 'dan'        then 'a0000000-0000-4000-8000-000000000005'::uuid
    when 'erin'       then 'a0000000-0000-4000-8000-000000000006'::uuid
    when 'gina'       then 'a0000000-0000-4000-8000-000000000007'::uuid
    when 'new'        then 'a0000000-0000-4000-8000-000000000008'::uuid
  end
$$;

create function tests.start_path(p_user text, p_label text) returns text language sql as $$
  select tests.uid(p_user) || '/' || tests.sid(p_label) || '/start-back.jpg'
$$;

-- ---------------------------------------------------------------------------
-- Fixture (as postgres)
-- ---------------------------------------------------------------------------
insert into public.sessions (id, user_id, status, started_at, ended_at, end_reason, active_seconds, timezone, privacy,
                             start_photo_path, start_photo_taken_at, end_photo_path, end_photo_taken_at, title)
values (tests.sid('alice done'), tests.uid('alice'), 'completed',
        '2026-12-20 18:00+00', '2026-12-20 19:00+00', 'user', 3300, 'UTC', 'friends',
        tests.start_path('alice', 'alice done'), '2026-12-20 18:00+00',
        tests.uid('alice') || '/' || tests.sid('alice done') || '/end-back.jpg', '2026-12-20 19:00+00', 'Legs');

insert into public.sessions (id, user_id, status, started_at, active_seconds, timezone, privacy,
                             start_photo_path, start_photo_taken_at, updated_at)
select tests.sid(label), tests.uid(who), status::public.session_status, now() - started, active, 'UTC', 'friends',
       tests.start_path(who, label), now() - started, now() - updated
from (values ('alice live', 'alice', 'in_progress', interval '30 minutes', interval '0',        600),
             ('bob',        'bob',   'in_progress', interval '14 hours',   interval '13 hours', 7200),
             ('cara',       'cara',  'paused',      interval '13 hours',   interval '13 hours', 100),
             ('dan',        'dan',   'in_progress', interval '14 hours',   interval '1 hour',   0),
             ('erin',       'erin',  'in_progress', interval '2 hours',    interval '2 hours',  0),
             ('gina',       'gina',  'in_progress', interval '13 hours',   interval '13 hours', 0)
     ) v(label, who, status, started, updated, active);

insert into public.session_pauses (id, session_id, user_id, started_at)
  values ('b0000000-0000-4000-8000-000000000001', tests.sid('gina'), tests.uid('gina'), now() - interval '12 hours 50 minutes');

-- ---------------------------------------------------------------------------
-- Completed timing is final
-- ---------------------------------------------------------------------------
select tests.login('alice');
select lives_ok(
  $$ update public.sessions
     set started_at = '2026-12-20 15:00+00', ended_at = '2026-12-20 21:00+00', active_seconds = 21000,
         end_reason = 'countdown_complete', timezone = 'Asia/Tokyo', title = 'Leg day'
     where id = 'a0000000-0000-4000-8000-000000000001' $$,
  'an update to a completed session doesn''t fail (so a late sync never errors)');
select is((select started_at from public.sessions where id = tests.sid('alice done')), '2026-12-20 18:00+00'::timestamptz,
  'started_at is kept');
select is((select ended_at from public.sessions where id = tests.sid('alice done')), '2026-12-20 19:00+00'::timestamptz,
  'ended_at is kept');
select is((select active_seconds from public.sessions where id = tests.sid('alice done')), 3300,
  'active_seconds is kept');
select is((select end_reason::text || ' ' || timezone from public.sessions where id = tests.sid('alice done')), 'user UTC',
  'end_reason and timezone are kept');
select is((select title from public.sessions where id = tests.sid('alice done')), 'Leg day',
  'the title still changes');
select throws_ok(
  $$ update public.sessions set status = 'in_progress', ended_at = null, end_reason = null
     where id = 'a0000000-0000-4000-8000-000000000001' $$,
  '22023', null, 'a completed session still can''t be reopened');

select lives_ok(
  $$ update public.sessions set active_seconds = 900 where id = 'a0000000-0000-4000-8000-000000000002' $$,
  'a running session''s timing can still change');
select is((select active_seconds from public.sessions where id = tests.sid('alice live')), 900, 'and it does');

-- ---------------------------------------------------------------------------
-- No future times
-- ---------------------------------------------------------------------------
select throws_ok(
  $$ update public.sessions set started_at = now() + interval '2 hours'
     where id = 'a0000000-0000-4000-8000-000000000002' $$,
  '23514', null, 'started_at more than an hour ahead is rejected');
select lives_ok(
  $$ update public.sessions set started_at = now() + interval '30 minutes'
     where id = 'a0000000-0000-4000-8000-000000000002' $$,
  'a phone clock up to an hour ahead is tolerated');
select throws_ok(
  $$ update public.sessions set status = 'completed', ended_at = now() + interval '3 hours', end_reason = 'user',
            end_photo_path = auth.uid() || '/a0000000-0000-4000-8000-000000000002/end-back.jpg', end_photo_taken_at = now()
     where id = 'a0000000-0000-4000-8000-000000000002' $$,
  '23514', null, 'ended_at more than an hour ahead is rejected');

-- ---------------------------------------------------------------------------
-- Abandoned sessions
-- ---------------------------------------------------------------------------
select tests.logout();
select ok(not has_function_privilege('authenticated', 'private.end_abandoned_sessions(interval)', 'execute')
          and not has_function_privilege('anon', 'private.end_abandoned_sessions(interval)', 'execute'),
  'clients can''t run the abandoned-session job');
select is((select schedule || ' | ' || command from cron.job where jobname = 'end-abandoned-sessions'),
  '*/15 * * * * | select private.end_abandoned_sessions()', 'the job runs every 15 minutes');

select is(private.end_abandoned_sessions(), 3, 'three sessions were abandoned');

select is((select status::text || ' ' || end_reason::text from public.sessions where id = tests.sid('bob')),
  'completed abandoned', 'a running session with no news for 13 hours is ended as abandoned');
select is((select ended_at from public.sessions where id = tests.sid('bob')), now() - interval '13 hours',
  'it ends at the last update the server saw');
select is((select active_seconds from public.sessions where id = tests.sid('bob')), 3600,
  'active time is capped to fit');
select is((select end_photo_path from public.sessions where id = tests.sid('bob')), null, 'no end photo is needed');
select is((select status::text from public.sessions where id = tests.sid('cara')), 'completed',
  'a paused session with no open pause row is ended too');
select is((select ended_at from public.sessions where id = tests.sid('cara')), now() - interval '13 hours',
  'at its start, the last thing the server knew');
select is((select ended_at from public.session_pauses where id = 'b0000000-0000-4000-8000-000000000001'),
  now() - interval '12 hours 50 minutes', 'an open pause is closed (never before it started)');
select is((select status::text from public.sessions where id = tests.sid('dan')), 'in_progress',
  'a session updated recently is left alone');
select is((select status::text from public.sessions where id = tests.sid('erin')), 'in_progress',
  'a session started 2 hours ago is left alone');
select is(private.end_abandoned_sessions(), 0, 'running the job again changes nothing');

select tests.login('bob');
select lives_ok(
  format($$ insert into public.sessions (id, started_at, start_photo_path, start_photo_taken_at)
            values (%L, now(), %L, now()) $$, tests.sid('new'), tests.start_path('bob', 'new')),
  'bob can start a new workout again');

-- ---------------------------------------------------------------------------
-- Storage file names
-- ---------------------------------------------------------------------------
select tests.login('alice');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values ('session-photos', %L) $$,
         tests.uid('alice') || '/' || tests.sid('alice live') || '/end-front.jpg'),
  'a check-in photo uploads at its exact path');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values ('session-photos', %L) $$,
         tests.uid('alice') || '/' || tests.sid('alice live') || '/extra-1.jpg'),
  '42501', null, 'any other file name is refused');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values ('session-photos', %L) $$,
         tests.uid('alice') || '/' || tests.sid('alice live') || '/start-back.jpg/more.jpg'),
  '42501', null, 'deeper paths are refused');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values ('session-photos', %L) $$,
         tests.uid('alice') || '/' || upper(tests.sid('alice live')::text) || '/start-back.jpg'),
  '42501', null, 'the session id must be lowercase, as the session row stores it');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values ('avatars', %L) $$,
         tests.uid('alice') || '/avatar.jpg'),
  'the avatar uploads at {user_id}/avatar.jpg');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values ('avatars', %L) $$,
         tests.uid('alice') || '/avatar-2.png'),
  '42501', null, 'one avatar file per user');

select * from finish();
rollback;
