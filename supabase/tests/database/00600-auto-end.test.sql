-- Auto-end: sessions paused for more than 20 minutes are completed by a pg_cron job.
--
-- alice: paused 25 min ago (plus an earlier, closed pause)  -> ended
-- bob:   paused 10 min ago                                  -> untouched
-- cara:  running, with an old closed pause                   -> untouched
-- dan:   paused 25 min ago, phone reported too much active time -> ended, active time capped
-- erin:  status paused but the pause row hasn't synced yet  -> untouched
begin;
select plan(20);

select tests.create_user(n) from unnest(array['alice', 'bob', 'cara', 'dan', 'erin']) n;

create function tests.sid(p_user text) returns uuid language sql immutable as $$
  select case p_user
    when 'alice' then 'a0000000-0000-4000-8000-000000000001'::uuid
    when 'bob'   then 'a0000000-0000-4000-8000-000000000002'::uuid
    when 'cara'  then 'a0000000-0000-4000-8000-000000000003'::uuid
    when 'dan'   then 'a0000000-0000-4000-8000-000000000004'::uuid
    when 'erin'  then 'a0000000-0000-4000-8000-000000000005'::uuid
  end
$$;

-- Fixture (as postgres). Every session started 60 minutes ago.
insert into public.sessions (id, user_id, status, started_at, active_seconds, timezone, privacy,
                             start_photo_path, start_photo_taken_at)
select tests.sid(u), tests.uid(u), status::public.session_status, now() - interval '60 minutes', active, 'UTC', 'friends',
       tests.uid(u) || '/' || tests.sid(u) || '/start-back.jpg', now() - interval '60 minutes'
from (values ('alice', 'paused', 1500), ('bob', 'paused', 2900), ('cara', 'in_progress', 0),
             ('dan', 'paused', 3000), ('erin', 'paused', 0)) v(u, status, active);

insert into public.session_pauses (id, session_id, user_id, started_at, ended_at) values
  ('b0000000-0000-4000-8000-000000000001', tests.sid('alice'), tests.uid('alice'), now() - interval '50 minutes', now() - interval '45 minutes'),
  ('b0000000-0000-4000-8000-000000000002', tests.sid('alice'), tests.uid('alice'), now() - interval '25 minutes', null),
  ('b0000000-0000-4000-8000-000000000003', tests.sid('bob'),   tests.uid('bob'),   now() - interval '10 minutes', null),
  ('b0000000-0000-4000-8000-000000000004', tests.sid('cara'),  tests.uid('cara'),  now() - interval '50 minutes', now() - interval '40 minutes'),
  ('b0000000-0000-4000-8000-000000000005', tests.sid('dan'),   tests.uid('dan'),   now() - interval '25 minutes', null);

-- ---------------------------------------------------------------------------
-- The job
-- ---------------------------------------------------------------------------
select is((select schedule || ' | ' || command from cron.job where jobname = 'auto-end-paused-sessions'),
  '* * * * * | select private.auto_end_paused_sessions()',
  'a cron job runs the auto-end every minute');
select ok(not has_function_privilege('authenticated', 'private.auto_end_paused_sessions(interval)', 'execute')
          and not has_function_privilege('anon', 'private.auto_end_paused_sessions(interval)', 'execute'),
  'clients cannot run the auto-end themselves');

select is(private.auto_end_paused_sessions(), 2, 'two sessions were paused for more than 20 minutes');

-- ---------------------------------------------------------------------------
-- alice: ended at the moment her pause started
-- ---------------------------------------------------------------------------
select is((select status::text || ' ' || end_reason::text from public.sessions where id = tests.sid('alice')),
  'completed pause_timeout', 'a session paused 25 minutes is completed with end reason pause_timeout');
select is((select ended_at from public.sessions where id = tests.sid('alice')), now() - interval '25 minutes',
  'ended_at is the start of the pause');
select is((select total_seconds from public.sessions where id = tests.sid('alice')), 35 * 60,
  'total time runs from start to the pause');
select is((select end_photo_path from public.sessions where id = tests.sid('alice')), null,
  'no end photo is needed');
select is((select ended_at from public.session_pauses where id = 'b0000000-0000-4000-8000-000000000002'),
  now() - interval '25 minutes', 'the open pause is closed at the session end');
select is((select ended_at from public.session_pauses where id = 'b0000000-0000-4000-8000-000000000001'),
  now() - interval '45 minutes', 'earlier closed pauses are left alone');
select is((select active_seconds from public.sessions where id = tests.sid('alice')), 1500,
  'active time reported by the phone is kept when it fits');

-- dan: active time can't exceed the time before the pause
select is((select status::text from public.sessions where id = tests.sid('dan')), 'completed', 'dan''s session is ended too');
select is((select active_seconds from public.sessions where id = tests.sid('dan')), 35 * 60,
  'active time is capped at the time before the pause');

-- ---------------------------------------------------------------------------
-- Untouched
-- ---------------------------------------------------------------------------
select is((select status::text from public.sessions where id = tests.sid('bob')), 'paused',
  'a session paused 10 minutes keeps running');
select is((select ended_at from public.session_pauses where id = 'b0000000-0000-4000-8000-000000000003'), null,
  'and its pause stays open');
select is((select status::text from public.sessions where id = tests.sid('cara')), 'in_progress',
  'a running session with an old, finished pause is untouched');
select is((select status::text from public.sessions where id = tests.sid('erin')), 'paused',
  'a paused session with no open pause on the server is left for the phone');

select is(private.auto_end_paused_sessions(), 0, 'running the job again changes nothing');

-- bob's pause crosses 20 minutes
update public.session_pauses set started_at = now() - interval '21 minutes' where id = 'b0000000-0000-4000-8000-000000000003';
select is(private.auto_end_paused_sessions(), 1, 'a session is ended once its pause passes 20 minutes');

-- ---------------------------------------------------------------------------
-- The phone, coming back afterwards
-- ---------------------------------------------------------------------------
select tests.login('alice');
select throws_ok($$ update public.sessions set status = 'in_progress', ended_at = null, end_reason = null
                    where id = 'a0000000-0000-4000-8000-000000000001' $$,
  '22023', null, 'a queued resume after an auto-end fails as a permanent error');
select lives_ok($$ insert into public.sessions (id, started_at, start_photo_path, start_photo_taken_at)
                   values ('a0000000-0000-4000-8000-000000000011', now(),
                           tests.uid('alice') || '/a0000000-0000-4000-8000-000000000011/start-back.jpg', now()) $$,
  'the user can start a new session');

select * from finish();
rollback;
