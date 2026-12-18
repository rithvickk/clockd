-- Privacy: who can see a session and everything attached to it.
--
-- alice owns four sessions:  private · friends · crew (shared to Dawn Patrol) · crew (shared nowhere)
-- bob   is alice's friend
-- cara  is in alice's crew, not a friend
-- dan   is a stranger
-- eve   is in alice's crew, but alice blocked her
begin;
select plan(46);

select tests.create_user(n) from unnest(array['alice', 'bob', 'cara', 'dan', 'eve']) n;


create function tests.sid(label text) returns uuid language sql immutable as $$
  select case label
    when 'private'  then 'a0000000-0000-4000-8000-000000000001'::uuid
    when 'friends'  then 'a0000000-0000-4000-8000-000000000002'::uuid
    when 'crew'     then 'a0000000-0000-4000-8000-000000000003'::uuid
    when 'unshared' then 'a0000000-0000-4000-8000-000000000004'::uuid
  end
$$;

-- Every row, in every table, that hangs off a session, as the current user sees it.
create function tests.rows_referencing(p_session uuid) returns int language sql security invoker as $$
  select ((select count(*) from public.sessions          where id = p_session)
        + (select count(*) from public.session_exercises where session_id = p_session)
        + (select count(*) from public.sets              where session_id = p_session)
        + (select count(*) from public.personal_records  where session_id = p_session)
        + (select count(*) from public.comments          where session_id = p_session)
        + (select count(*) from public.kudos             where session_id = p_session)
        + (select count(*) from public.session_tags      where session_id = p_session)
        + (select count(*) from public.session_crews     where session_id = p_session)
        + (select count(*) from public.session_pauses    where session_id = p_session)
        + (select count(*) from public.session_locations where session_id = p_session)
        + (select count(*) from storage.objects          where private.storage_session_id(name) = p_session)
  )::int
$$;

create function tests.visible_sessions() returns text language sql security invoker as $$
  select coalesce(string_agg(
    case id when tests.sid('private') then 'private' when tests.sid('friends') then 'friends'
            when tests.sid('crew') then 'crew' when tests.sid('unshared') then 'unshared' end,
    ',' order by id), '')
  from public.sessions
$$;

-- ---------------------------------------------------------------------------
-- Fixture (as postgres)
-- ---------------------------------------------------------------------------
insert into public.friendships (requester_id, addressee_id, status) values
  (tests.uid('bob'), tests.uid('alice'), 'accepted'),
  (tests.uid('eve'), tests.uid('alice'), 'accepted');

insert into public.crews (id, name, owner_id)
  values ('c0000000-0000-4000-8000-000000000001', 'Dawn Patrol', tests.uid('alice'));
insert into public.crew_members (crew_id, user_id) values
  ('c0000000-0000-4000-8000-000000000001', tests.uid('cara')),
  ('c0000000-0000-4000-8000-000000000001', tests.uid('eve'));

insert into public.blocks (blocker_id, blocked_id) values (tests.uid('alice'), tests.uid('eve'));

insert into public.sessions (id, user_id, status, started_at, ended_at, end_reason, active_seconds, timezone, privacy,
                             start_photo_path, start_photo_taken_at, end_photo_path, end_photo_taken_at)
select tests.sid(label), tests.uid('alice'), 'completed',
       '2026-12-01 18:00+00'::timestamptz + (n || ' days')::interval,
       '2026-12-01 19:00+00'::timestamptz + (n || ' days')::interval,
       'user', 3300, 'UTC', privacy::public.privacy_level,
       tests.uid('alice') || '/' || tests.sid(label) || '/start-back.jpg', '2026-12-01 18:00+00',
       tests.uid('alice') || '/' || tests.sid(label) || '/end-back.jpg',   '2026-12-01 19:00+00'
from (values (1, 'private', 'private'), (2, 'friends', 'friends'),
             (3, 'crew', 'crew'), (4, 'unshared', 'crew')) v(n, label, privacy);

insert into public.session_crews (session_id, crew_id)
  values (tests.sid('crew'), 'c0000000-0000-4000-8000-000000000001');

insert into public.exercises (id, owner_id, name, primary_muscle) values
  ('e0000000-0000-4000-8000-000000000001', tests.uid('alice'), 'Secret Lift', 'back'),
  ('e0000000-0000-4000-8000-000000000002', tests.uid('alice'), 'Shared Lift', 'back');

insert into public.session_exercises (id, session_id, user_id, exercise_id)
select ('b0000000-0000-4000-8000-00000000000' || n)::uuid, tests.sid(label), tests.uid('alice'),
       case label when 'private' then 'e0000000-0000-4000-8000-000000000001'::uuid
                  when 'friends' then 'e0000000-0000-4000-8000-000000000002'::uuid
                  else (select id from public.exercises where name = 'Back Squat' and owner_id is null) end
from (values (1, 'private'), (2, 'friends'), (3, 'crew'), (4, 'unshared')) v(n, label);

insert into public.sets (id, session_exercise_id, session_id, user_id, exercise_id, reps, weight_kg, completed_at)
select ('d0000000-0000-4000-8000-00000000000' || right(se.id::text, 1))::uuid, se.id, se.session_id,
       se.user_id, se.exercise_id, 5, 100, now()
from public.session_exercises se;

insert into public.personal_records (user_id, exercise_id, session_id, set_id, kind, value_kg, achieved_at)
select user_id, exercise_id, session_id, id, 'estimated_1rm', 116.67, now() from public.sets;

insert into public.comments (session_id, user_id, body)
select id, tests.uid('alice'), 'felt strong' from public.sessions;

insert into public.session_pauses (session_id, user_id, started_at, ended_at)
select id, user_id, started_at + interval '10 minutes', started_at + interval '15 minutes' from public.sessions;

insert into public.tags (id, user_id, name) values
  ('f0000000-0000-4000-8000-000000000001', tests.uid('alice'), 'Secret'),
  ('f0000000-0000-4000-8000-000000000002', tests.uid('alice'), 'Legs');
insert into public.session_tags values
  (tests.sid('private'), 'f0000000-0000-4000-8000-000000000001'),
  (tests.sid('friends'), 'f0000000-0000-4000-8000-000000000002');

insert into storage.objects (bucket_id, name)
select 'session-photos', path from public.sessions, unnest(array[start_photo_path, end_photo_path]) path;

insert into public.session_locations (session_id, moment, user_id, latitude, longitude, accuracy_m, recorded_at)
select id, m::public.checkin_moment, user_id, 40.7128, -74.0060, 12, started_at
from public.sessions, unnest(array['start', 'end']) m;

-- ---------------------------------------------------------------------------
-- Who sees which sessions
-- ---------------------------------------------------------------------------
select tests.login('alice');
select is(tests.visible_sessions(), 'private,friends,crew,unshared', 'alice sees all her sessions');
select is(tests.rows_referencing(tests.sid('private')), 11,
  'alice sees all 11 rows attached to her private session (so the leak counter really counts)');

select tests.login('bob');
select is(tests.visible_sessions(), 'friends', 'a friend sees only the friends session');
select tests.login('cara');
select is(tests.visible_sessions(), 'crew', 'a crewmate sees only the session shared with the crew');
select tests.login('dan');
select is(tests.visible_sessions(), '', 'a stranger sees nothing');
select tests.login('eve');
select is(tests.visible_sessions(), '', 'a blocked crewmate sees nothing');

-- ---------------------------------------------------------------------------
-- The private session never leaks, in any table or in storage
-- ---------------------------------------------------------------------------
select tests.login('bob');
select is(tests.rows_referencing(tests.sid('private')), 0, 'private session: nothing leaks to a friend');
select tests.login('cara');
select is(tests.rows_referencing(tests.sid('private')), 0, 'private session: nothing leaks to a crewmate');
select tests.login('dan');
select is(tests.rows_referencing(tests.sid('private')), 0, 'private session: nothing leaks to a stranger');
select tests.login('eve');
select is(tests.rows_referencing(tests.sid('private')), 0, 'private session: nothing leaks to a blocked user');

-- Crew-privacy session that wasn't shared with any crew behaves like private.
select tests.login('cara');
select is(tests.rows_referencing(tests.sid('unshared')), 0, 'unshared crew session: nothing leaks to a crewmate');
select tests.login('bob');
select is(tests.rows_referencing(tests.sid('unshared')), 0, 'unshared crew session: nothing leaks to a friend');
select is(tests.rows_referencing(tests.sid('crew')), 0, 'crew session: nothing leaks to a friend outside the crew');

-- What a permitted viewer does see.
select tests.login('bob');
select is((select count(*)::int from public.sets where session_id = tests.sid('friends')), 1, 'friend sees the sets');
select is((select count(*)::int from public.personal_records where session_id = tests.sid('friends')), 1, 'friend sees the PR');
select is((select count(*)::int from storage.objects where private.storage_session_id(name) = tests.sid('friends')), 2,
  'friend can read the start and end photos');
select is((select count(*)::int from public.session_locations), 0,
  'exact location is owner-only, even for visible sessions');
select is((select count(*)::int from public.session_pauses), 0, 'pauses are owner-only, even for visible sessions');
select is((select array_agg(name order by name) from public.tags), array['Legs'], 'friend sees only tags on visible sessions');
select is((select array_agg(name order by name) from public.exercises where owner_id is not null), array['Shared Lift'],
  'friend sees custom exercises only from visible sessions');

select tests.login('dan');
select is((select count(*)::int from public.exercises where owner_id is not null), 0, 'stranger sees no custom exercises');
select is((select count(*)::int from storage.objects), 0, 'stranger sees no photos');
select is((select count(*)::int from public.tags), 0, 'stranger sees no tags');

-- ---------------------------------------------------------------------------
-- Writes need visibility too
-- ---------------------------------------------------------------------------
select tests.login('bob');
select lives_ok($$ insert into public.kudos (session_id) values (tests.sid('friends')) $$, 'friend can give kudos');
select throws_ok($$ insert into public.kudos (session_id) values (tests.sid('private')) $$,
  '42501', null, 'no kudos on a private session');
select throws_ok($$ insert into public.comments (session_id, body) values (tests.sid('private'), 'hi') $$,
  '42501', null, 'no comments on a private session');
select is((select count(*)::int from storage.objects where private.storage_session_id(name) = tests.sid('private')), 0,
  'friend cannot read the private session''s photos');
select is((select count(*)::int from storage.objects where bucket_id = 'session-photos'), 2,
  'friend can read exactly the two photos of the one visible session');

select tests.login('dan');
select throws_ok($$ insert into public.kudos (session_id) values (tests.sid('friends')) $$,
  '42501', null, 'strangers cannot give kudos');
select is(tests.rows_referencing(tests.sid('friends')), 0, 'stranger cannot see the kudos either');

select tests.login('cara');
select throws_ok($$ insert into public.session_crews values (tests.sid('unshared'), 'c0000000-0000-4000-8000-000000000001') $$,
  '42501', null, 'only the owner can share a session to a crew');
select lives_ok($$ insert into public.kudos (session_id) values (tests.sid('crew')) $$, 'crewmate can give kudos on the crew session');

select tests.login('alice');
select throws_ok($$ insert into public.kudos (session_id) values (tests.sid('friends')) $$,
  '42501', null, 'no kudos on your own session');

-- ---------------------------------------------------------------------------
-- Visibility follows relationship and privacy changes
-- ---------------------------------------------------------------------------
-- Comments from someone the viewer blocked are hidden.
select tests.logout();
insert into public.comments (session_id, user_id, body) values (tests.sid('friends'), tests.uid('bob'), 'nice');
insert into public.friendships (requester_id, addressee_id, status) values (tests.uid('dan'), tests.uid('alice'), 'accepted');
insert into public.blocks (blocker_id, blocked_id) values (tests.uid('dan'), tests.uid('bob'));
select tests.login('dan');
select is((select count(*)::int from public.comments where session_id = tests.sid('friends')), 1,
  'comments from a user you blocked are hidden');
select is((select count(*)::int from public.kudos where session_id = tests.sid('friends')), 0,
  'kudos from a user you blocked are hidden');

-- Unfriending removes access.
select tests.login('bob');
delete from public.friendships where tests.uid('alice') in (requester_id, addressee_id);
select is(tests.visible_sessions(), '', 'after unfriending, the friends session disappears');
select tests.logout();
insert into public.friendships (requester_id, addressee_id, status) values (tests.uid('bob'), tests.uid('alice'), 'accepted');

-- Switching a session to private hides it.
select tests.login('alice');
update public.sessions set privacy = 'private' where id = tests.sid('friends');
select tests.login('bob');
select is(tests.visible_sessions(), '', 'making a session private hides it from friends');
select is(tests.rows_referencing(tests.sid('friends')), 0, '...along with everything attached to it');

-- Leaving the crew removes access.
select tests.login('cara');
delete from public.crew_members where user_id = auth.uid();
select is(tests.visible_sessions(), '', 'after leaving the crew, crew sessions disappear');
select tests.logout();
insert into public.crew_members (crew_id, user_id) values ('c0000000-0000-4000-8000-000000000001', tests.uid('cara'));

-- The owner removing a member removes access.
select tests.login('alice');
delete from public.crew_members where user_id = tests.uid('cara');
select tests.login('cara');
select is(tests.visible_sessions(), '', 'a member removed by the owner loses access');

-- Blocking in the other direction (viewer blocks owner) also hides sessions.
select tests.logout();
insert into public.crew_members (crew_id, user_id) values ('c0000000-0000-4000-8000-000000000001', tests.uid('cara'));
select tests.login('cara');
select is(tests.visible_sessions(), 'crew', 'cara rejoined and sees the crew session again');
insert into public.blocks (blocked_id) values (tests.uid('alice'));
select is(tests.visible_sessions(), '', 'a viewer who blocks the owner no longer sees their sessions');

-- Deleting a session deletes its media rows' visibility with it.
select tests.login('alice');
delete from public.sessions where id = tests.sid('crew');
select is(tests.rows_referencing(tests.sid('crew')), 2, 'deleting a session cascades to its rows; the owner still sees the 2 photo files to clean up');

-- Signed-out callers see nothing at all.
select tests.login_anon();
select throws_ok($$ select count(*) from public.sets $$, '42501', null, 'anon cannot read sets');
select throws_ok($$ select count(*) from public.comments $$, '42501', null, 'anon cannot read comments');
select is((select count(*)::int from storage.objects), 0, 'anon sees no storage objects');

select * from finish();
rollback;
