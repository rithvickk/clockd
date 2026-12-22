-- App blocking: preferences are owner-only; per-session fields are written by
-- the owner and visible under the session's privacy rules.
--
-- bob is alice's friend; dan is a stranger.
begin;
select plan(17);

select tests.create_user(n) from unnest(array['alice', 'bob', 'dan']) n;
insert into public.friendships (requester_id, addressee_id, status)
  values (tests.uid('bob'), tests.uid('alice'), 'accepted');

create function tests.photo(p_user text, p_session text) returns text language sql stable as $$
  select tests.uid(p_user) || '/' || p_session || '/start-back.jpg'
$$;

-- ---------------------------------------------------------------------------
-- Preferences
-- ---------------------------------------------------------------------------
select tests.login('alice');
select is((select block_apps_during_workouts::text || ' ' || allow_unlock_anyway::text from public.user_preferences),
  'false true', 'app blocking is off by default, and unlocking anyway is allowed by default');
select lives_ok($$ update public.user_preferences set block_apps_during_workouts = true, allow_unlock_anyway = false $$,
  'the user turns on app blocking and turns off unlocking anyway');
select is((select block_apps_during_workouts::text || ' ' || allow_unlock_anyway::text from public.user_preferences),
  'true false', 'the preferences are saved');
select throws_ok($$ update public.user_preferences set block_apps_during_workouts = null $$,
  '23502', null, 'the preferences cannot be null');

select tests.login('bob');
select is((select count(*)::int from public.user_preferences where user_id = tests.uid('alice')), 0,
  'others cannot read your app-blocking preferences');
update public.user_preferences set allow_unlock_anyway = true where user_id = tests.uid('alice');
select tests.login('alice');
select is((select allow_unlock_anyway from public.user_preferences), false,
  'others cannot change your app-blocking preferences');

-- ---------------------------------------------------------------------------
-- Sessions
-- ---------------------------------------------------------------------------
select tests.login('dan');
insert into public.sessions (id, started_at, start_photo_path, start_photo_taken_at)
  values ('a0000000-0000-4000-8000-000000000009', now(), tests.photo('dan', 'a0000000-0000-4000-8000-000000000009'), now());
select is((select apps_blocked::text || ' ' || unlock_count from public.sessions),
  'false 0', 'sessions default to no blocking and no unlocks');

select tests.login('alice');
select lives_ok($$ insert into public.sessions (id, started_at, privacy, apps_blocked, start_photo_path, start_photo_taken_at)
                   values ('a0000000-0000-4000-8000-000000000001', now() - interval '1 hour', 'friends', true,
                           tests.photo('alice', 'a0000000-0000-4000-8000-000000000001'), now() - interval '1 hour') $$,
  'the owner starts a session with apps blocked');
select lives_ok($$ update public.sessions set unlock_count = 2 where id = 'a0000000-0000-4000-8000-000000000001' $$,
  'the owner records unlocks');
select throws_ok($$ update public.sessions set unlock_count = -1 where id = 'a0000000-0000-4000-8000-000000000001' $$,
  '23514', null, 'the unlock count cannot be negative');
select throws_ok($$ update public.sessions set apps_blocked = null where id = 'a0000000-0000-4000-8000-000000000001' $$,
  '23502', null, 'apps_blocked cannot be null');
update public.sessions set status = 'completed', ended_at = now(), end_reason = 'pause_timeout'
  where id = 'a0000000-0000-4000-8000-000000000001';
insert into public.sessions (id, started_at, privacy, apps_blocked, unlock_count, status, ended_at, end_reason,
                             start_photo_path, start_photo_taken_at)
  values ('a0000000-0000-4000-8000-000000000002', now() - interval '3 hours', 'private', true, 5,
          'completed', now() - interval '2 hours', 'pause_timeout',
          tests.photo('alice', 'a0000000-0000-4000-8000-000000000002'), now() - interval '3 hours');

select tests.login('bob');
select is((select apps_blocked::text || ' ' || unlock_count from public.sessions
           where id = 'a0000000-0000-4000-8000-000000000001'),
  'true 2', 'a friend sees whether apps were blocked and how often they were unlocked');
select is((select count(*)::int from public.sessions where id = 'a0000000-0000-4000-8000-000000000002'), 0,
  'a friend does not see them on a private session');
update public.sessions set unlock_count = 0, apps_blocked = false where id = 'a0000000-0000-4000-8000-000000000001';
select throws_ok($$ insert into public.sessions (user_id, started_at, apps_blocked) values (tests.uid('alice'), now(), false) $$,
  '42501', null, 'others cannot create sessions with these fields for you');

select tests.login('dan');
select is((select count(*)::int from public.sessions where user_id = tests.uid('alice')), 0,
  'a stranger sees none of them');

select tests.login('alice');
select is((select apps_blocked::text || ' ' || unlock_count from public.sessions
           where id = 'a0000000-0000-4000-8000-000000000001'),
  'true 2', 'others cannot change them');
select lives_ok($$ update public.sessions set unlock_count = 3 where id = 'a0000000-0000-4000-8000-000000000001' $$,
  'the owner can still correct them after the session ends');

select * from finish();
rollback;
