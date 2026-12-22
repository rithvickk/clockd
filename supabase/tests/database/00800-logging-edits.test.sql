-- Editing and deleting logged exercises and sets: the owner can, nobody else can.
--
-- alice owns a friends-privacy session with two logged exercises:
--   squat (sets 1, 2)   bench (set 3)
-- bob is alice's friend (he can see the session); dan is a stranger.
begin;
select plan(29);

select tests.create_user(n) from unnest(array['alice', 'bob', 'dan']) n;
insert into public.friendships (requester_id, addressee_id, status)
  values (tests.uid('bob'), tests.uid('alice'), 'accepted');

create function tests.ex(p_name text) returns uuid language sql stable as $$
  select id from public.exercises where owner_id is null and name = p_name
$$;
create function tests.set_row(p_id uuid) returns text language sql security invoker as $$
  select coalesce((select reps || 'x' || weight_kg || ' #' || position || ' ' || coalesce(rpe::text, '-')
                   from public.sets where id = p_id), 'gone')
$$;

-- Fixture (as postgres)
insert into public.sessions (id, user_id, status, started_at, ended_at, end_reason, active_seconds, timezone, privacy,
                             start_photo_path, start_photo_taken_at, end_photo_path, end_photo_taken_at)
values ('a0000000-0000-4000-8000-000000000001', tests.uid('alice'), 'completed',
        now() - interval '2 hours', now() - interval '1 hour', 'user', 3000, 'UTC', 'friends',
        tests.uid('alice') || '/a0000000-0000-4000-8000-000000000001/start-back.jpg', now() - interval '2 hours',
        tests.uid('alice') || '/a0000000-0000-4000-8000-000000000001/end-back.jpg', now() - interval '1 hour');
insert into public.session_exercises (id, session_id, exercise_id, position) values
  ('b0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', tests.ex('Back Squat'), 0),
  ('b0000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', tests.ex('Barbell Bench Press'), 1);
insert into public.sets (id, session_exercise_id, position, reps, weight_kg) values
  ('c0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 0, 5, 140),
  ('c0000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001', 1, 5, 140),
  ('c0000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000002', 0, 8, 80);
-- A server-written PR on set 2 (phase 3 will create these).
insert into public.personal_records (user_id, exercise_id, session_id, set_id, kind, reps, value_kg, achieved_at)
  values (tests.uid('alice'), tests.ex('Back Squat'), 'a0000000-0000-4000-8000-000000000001',
          'c0000000-0000-4000-8000-000000000002', 'heaviest_for_reps', 5, 140, now() - interval '90 minutes');
insert into public.exercises (id, owner_id, name, primary_muscle)
  values ('e0000000-0000-4000-8000-000000000009', tests.uid('bob'), 'Bob Press', 'chest');

select ok(exists (select 1 from public.exercises where id = tests.ex('Back Squat'))
          and exists (select 1 from public.exercises where id = tests.ex('Barbell Bench Press'))
          and exists (select 1 from public.exercises where id = tests.ex('Deadlift')),
  'fixture: the catalog exercises exist');

-- ---------------------------------------------------------------------------
-- Others can't change anything
-- ---------------------------------------------------------------------------
select tests.login('bob');
select is(tests.set_row('c0000000-0000-4000-8000-000000000001'), '5x140.00 #0 -', 'a friend can see the sets');
select is_empty($$ update public.sets set reps = 1 returning id $$, 'a friend cannot edit the sets');
select is_empty($$ delete from public.sets returning id $$, 'a friend cannot delete the sets');
select is_empty($$ update public.session_exercises set notes = 'x', position = 9 returning id $$,
  'a friend cannot edit the logged exercises');
select is_empty($$ delete from public.session_exercises returning id $$, 'a friend cannot delete the logged exercises');

select tests.login('dan');
select is_empty($$ update public.sets set reps = 1 returning id $$, 'a stranger cannot edit the sets');
select is_empty($$ delete from public.session_exercises returning id $$, 'a stranger cannot delete the logged exercises');

select tests.login('alice');
select is(tests.set_row('c0000000-0000-4000-8000-000000000001') || ' / ' ||
          (select count(*) from public.sets)::text || ' sets / ' ||
          (select count(*) from public.session_exercises where notes is null and position < 2)::text || ' exercises',
  '5x140.00 #0 - / 3 sets / 2 exercises', 'nothing changed');

-- ---------------------------------------------------------------------------
-- The owner edits sets (on a finished session, as after syncing later)
-- ---------------------------------------------------------------------------
select results_eq($$ update public.sets set reps = 6, weight_kg = 142.5, rpe = 8.5, position = 2
                     where id = 'c0000000-0000-4000-8000-000000000001' returning id $$,
  $$ values ('c0000000-0000-4000-8000-000000000001'::uuid) $$,
  'the owner edits a set');
select is(tests.set_row('c0000000-0000-4000-8000-000000000001'), '6x142.50 #2 8.5', 'the edit is saved');
select is((select user_id::text || ' ' || session_id || ' ' || exercise_id from public.sets
           where id = 'c0000000-0000-4000-8000-000000000001'),
  tests.uid('alice') || ' a0000000-0000-4000-8000-000000000001 ' || tests.ex('Back Squat'),
  'an edited set keeps its user, session, and exercise');
select lives_ok($$ update public.sets set rpe = null, completed_at = now(), is_warmup = true, duration_seconds = 30, distance_m = 0
                   where id = 'c0000000-0000-4000-8000-000000000001' $$,
  'the owner can clear and set every editable column');
select throws_ok($$ update public.sets set reps = -1 where id = 'c0000000-0000-4000-8000-000000000001' $$,
  '23514', null, 'edits still have to be valid');
select throws_ok($$ update public.sets set session_exercise_id = 'b0000000-0000-4000-8000-000000000002'
                    where id = 'c0000000-0000-4000-8000-000000000001' $$,
  '42501', null, 'a set cannot be moved to another exercise (delete and re-add it)');
select throws_ok($$ update public.sets set user_id = tests.uid('bob') where id = 'c0000000-0000-4000-8000-000000000001' $$,
  '42501', null, 'a set''s owner cannot be changed');

-- ---------------------------------------------------------------------------
-- The owner edits logged exercises
-- ---------------------------------------------------------------------------
select results_eq($$ update public.session_exercises set position = 3, notes = 'Belt on top sets'
                     where id = 'b0000000-0000-4000-8000-000000000001' returning position::int, notes $$,
  $$ values (3, 'Belt on top sets') $$,
  'the owner reorders and annotates a logged exercise');
select lives_ok($$ update public.session_exercises set exercise_id = tests.ex('Deadlift')
                   where id = 'b0000000-0000-4000-8000-000000000001' $$,
  'the owner swaps the exercise');
select is((select string_agg(distinct exercise_id::text, ',') from public.sets
           where session_exercise_id = 'b0000000-0000-4000-8000-000000000001'),
  tests.ex('Deadlift')::text, 'the sets move to the new exercise');
select throws_ok($$ update public.session_exercises set exercise_id = 'e0000000-0000-4000-8000-000000000009'
                    where id = 'b0000000-0000-4000-8000-000000000001' $$,
  '42501', null, 'the owner cannot swap in someone else''s custom exercise');
select throws_ok($$ update public.session_exercises set session_id = gen_random_uuid()
                    where id = 'b0000000-0000-4000-8000-000000000001' $$,
  '42501', null, 'a logged exercise cannot be moved to another session');

-- ---------------------------------------------------------------------------
-- The owner deletes
-- ---------------------------------------------------------------------------
select results_eq($$ delete from public.sets where id = 'c0000000-0000-4000-8000-000000000002' returning id $$,
  $$ values ('c0000000-0000-4000-8000-000000000002'::uuid) $$,
  'the owner deletes a set, even one that set a PR');
select is((select count(*)::int from public.personal_records), 0, 'the PR from a deleted set goes with it');
select is_empty($$ delete from public.sets where id = 'c0000000-0000-4000-8000-000000000002' returning id $$,
  'deleting it again is harmless (a retried delete from the sync queue)');
select results_eq($$ delete from public.session_exercises where id = 'b0000000-0000-4000-8000-000000000002' returning id $$,
  $$ values ('b0000000-0000-4000-8000-000000000002'::uuid) $$,
  'the owner deletes a logged exercise');
select is(tests.set_row('c0000000-0000-4000-8000-000000000003'), 'gone', 'its sets are deleted with it');
select is((select count(*)::int from public.sets), 1, 'other sets are untouched');

select tests.login('bob');
select is((select count(*)::int from public.sets), 1, 'the friend sees the edited workout');
select is((select count(*)::int from public.session_exercises), 1, 'and the remaining exercise');

select * from finish();
rollback;
