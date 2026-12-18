-- Users can only write their own data, and integrity rules on sessions and logging.
begin;
select plan(29);

select tests.create_user('alice', '{"timezone": "America/New_York"}');
select tests.create_user('bob');

create function tests.squat() returns uuid language sql stable as $$
  select id from public.exercises where owner_id is null and name = 'Back Squat'
$$;

select cmp_ok((select count(*)::int from public.exercises where owner_id is null), '>=', 100,
  'the exercise catalog has at least 100 exercises');
select is_empty($$ select name from public.exercises where owner_id is null and primary_muscle is null $$,
  'every catalog exercise has a primary muscle group');

-- ---------------------------------------------------------------------------
-- Sessions
-- ---------------------------------------------------------------------------
select tests.login('alice');
select lives_ok($$
  insert into public.sessions (id, started_at) values ('a0000000-0000-4000-8000-000000000001', now() - interval '1 hour')
$$, 'alice starts a session');
select is((select privacy::text || ' ' || timezone from public.sessions), 'friends America/New_York',
  'privacy and time zone default from preferences');
select throws_ok($$ insert into public.sessions (started_at) values (now()) $$,
  '23505', null, 'only one running session at a time');
select throws_ok($$ insert into public.sessions (user_id, started_at) values (tests.uid('bob'), now()) $$,
  '42501', null, 'users cannot create sessions for someone else');
select throws_ok($$ insert into public.sessions (started_at, timezone, status, ended_at, end_reason)
                   values (now() - interval '2 hours', 'Nowhere/Land', 'completed', now() - interval '90 minutes', 'user') $$,
  '22023', null, 'invalid time zones are rejected');
select throws_ok($$ update public.sessions set status = 'completed', ended_at = now(), end_reason = 'user', active_seconds = 7200 $$,
  '23514', null, 'active time cannot exceed wall-clock time');
select throws_ok($$ update public.sessions set status = 'completed' $$,
  '23514', null, 'a completed session needs an end time');
select throws_ok($$ update public.sessions set mode = 'interval' $$,
  '23514', null, 'interval mode needs work, rest, and rounds');
select lives_ok($$ update public.sessions set status = 'completed', ended_at = now(), end_reason = 'user', active_seconds = 3000 $$,
  'alice ends the session');
select is((select total_seconds from public.sessions), 3600, 'total time is computed from start and end');
select throws_ok($$ update public.sessions set status = 'in_progress', ended_at = null, end_reason = null $$,
  '22023', null, 'a completed session cannot be reopened');

select tests.login('bob');
update public.sessions set notes = 'pwned';
delete from public.sessions;
select tests.login('alice');
select ok((select notes is null from public.sessions), 'others cannot edit or delete your session');

-- ---------------------------------------------------------------------------
-- Logging
-- ---------------------------------------------------------------------------
select tests.login('alice');
insert into public.session_exercises (id, session_id, exercise_id)
  values ('b0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', tests.squat());
insert into public.sets (session_exercise_id, reps, weight_kg)
  values ('b0000000-0000-4000-8000-000000000001', 5, 140);
select is((select user_id::text || ' ' || session_id::text || ' ' || exercise_id::text from public.sets),
  tests.uid('alice') || ' a0000000-0000-4000-8000-000000000001 ' || tests.squat(),
  'sets inherit user, session, and exercise from their parent');

insert into public.exercises (name, primary_muscle) values ('Zercher Squat', 'quads');
select is((select owner_id from public.exercises where name = 'Zercher Squat'), tests.uid('alice'),
  'custom exercises belong to their creator');
select throws_ok($$ insert into public.exercises (name, primary_muscle) values ('zercher squat', 'quads') $$,
  '23505', null, 'custom exercise names are unique per user (case-insensitive)');
update public.exercises set name = 'Squat' where id = tests.squat();
select is((select name from public.exercises where id = tests.squat()), 'Back Squat', 'catalog exercises are read-only');

select tests.login('bob');
insert into public.exercises (id, name, primary_muscle) values ('e0000000-0000-4000-8000-000000000009', 'Bob Press', 'chest');
select is((select count(*)::int from public.exercises where owner_id is not null), 1, 'users do not see others'' custom exercises');
select throws_ok($$ insert into public.session_exercises (session_id, exercise_id)
                   values ('a0000000-0000-4000-8000-000000000001', tests.squat()) $$,
  '42501', null, 'users cannot log exercises into someone else''s session');
select throws_ok($$ insert into public.sets (session_exercise_id, reps) values ('b0000000-0000-4000-8000-000000000001', 1) $$,
  '42501', null, 'users cannot add sets to someone else''s exercise');
select throws_ok($$ insert into public.personal_records (user_id, exercise_id, session_id, set_id, kind, value_kg, achieved_at)
                   select user_id, exercise_id, session_id, id, 'estimated_1rm', 999, now() from public.sets $$,
  '42501', null, 'clients cannot write personal records');

select tests.login('alice');
select throws_ok($$ insert into public.session_exercises (session_id, exercise_id)
                   values ('a0000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000009') $$,
  '42501', null, 'users cannot log another user''s custom exercise');

-- Tags
insert into public.tags (id, name) values ('f0000000-0000-4000-8000-000000000001', 'Legs');
select tests.login('bob');
insert into public.tags (id, name) values ('f0000000-0000-4000-8000-000000000002', 'Bob tag');
select throws_ok($$ insert into public.session_tags values ('a0000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000002') $$,
  '42501', null, 'users cannot tag someone else''s session');
select tests.login('alice');
select throws_ok($$ insert into public.session_tags values ('a0000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000002') $$,
  '42501', null, 'users cannot use someone else''s tag');

-- ---------------------------------------------------------------------------
-- Device tokens and storage
-- ---------------------------------------------------------------------------
select tests.login('alice');
select public.register_device_token(repeat('ab', 32), 'sandbox');
select tests.login('bob');
select is((select count(*)::int from public.device_tokens), 0, 'users cannot see others'' device tokens');
select public.register_device_token(repeat('AB', 32));
select tests.login('alice');
select is((select count(*)::int from public.device_tokens), 0,
  'a token re-registered by another account moves to that account');

select tests.login('bob');
select throws_ok(format($$ insert into storage.objects (bucket_id, name) values ('timelapses', '%s/a0000000-0000-4000-8000-000000000001/v.mp4') $$, tests.uid('alice')),
  '42501', null, 'users cannot upload into someone else''s folder');
select throws_ok(format($$ insert into storage.objects (bucket_id, name) values ('timelapses', '%s/a0000000-0000-4000-8000-000000000001/v.mp4') $$, tests.uid('bob')),
  '42501', null, 'users cannot upload media for a session they don''t own');

select * from finish();
rollback;
