-- Account deletion: the delete-account Edge Function lists the user's files with
-- account_storage_objects(), removes them through the Storage API, then deletes
-- the auth user. This proves the listing is exactly the user's own files and
-- that deleting the auth user leaves nothing of theirs behind in public.
--
-- alice is deleted; bob is her friend and keeps everything of his.
begin;
select plan(9);

select tests.create_user(n) from unnest(array['alice', 'bob']) n;

create function tests.id(label text) returns uuid language sql immutable as $$
  select case label
    when 'alice session' then 'a0000000-0000-4000-8000-000000000001'::uuid
    when 'bob session'   then 'a0000000-0000-4000-8000-000000000002'::uuid
    when 'alice crew'    then 'c0000000-0000-4000-8000-000000000001'::uuid
    when 'alice lift'    then 'e0000000-0000-4000-8000-000000000001'::uuid
  end
$$;

-- Rows in public that reference a user, through any foreign key to profiles.
create function tests.rows_of(p_user uuid) returns int language plpgsql as $$
declare
  fk record;
  n int;
  total int := (select count(*) from public.profiles where id = p_user);
begin
  for fk in
    select c.conrelid::regclass as tbl, a.attname as col
    from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
    where c.contype = 'f' and c.confrelid = 'public.profiles'::regclass
  loop
    execute format('select count(*) from %s where %I = $1', fk.tbl, fk.col) into n using p_user;
    total := total + n;
  end loop;
  return total;
end;
$$;

-- ---------------------------------------------------------------------------
-- Fixture (as postgres): alice has something in nearly every table.
-- ---------------------------------------------------------------------------
insert into public.friendships (requester_id, addressee_id, status)
  values (tests.uid('alice'), tests.uid('bob'), 'accepted');

insert into public.sessions (id, user_id, status, started_at, ended_at, end_reason, active_seconds, timezone, privacy,
                             start_photo_path, start_photo_taken_at, end_photo_path, end_photo_taken_at)
select tests.id(label), tests.uid(who), 'completed', now() - interval '2 hours', now() - interval '1 hour',
       'user', 3000, 'UTC', 'friends',
       tests.uid(who) || '/' || tests.id(label) || '/start-back.jpg', now() - interval '2 hours',
       tests.uid(who) || '/' || tests.id(label) || '/end-back.jpg', now() - interval '1 hour'
from (values ('alice', 'alice session'), ('bob', 'bob session')) v(who, label);

insert into public.session_pauses (session_id, user_id, started_at, ended_at)
  values (tests.id('alice session'), tests.uid('alice'), now() - interval '90 minutes', now() - interval '85 minutes');
insert into public.session_locations (session_id, user_id, moment, latitude, longitude, recorded_at)
  values (tests.id('alice session'), tests.uid('alice'), 'start', 40.7, -74.0, now() - interval '2 hours');
insert into public.exercises (id, owner_id, name, primary_muscle)
  values (tests.id('alice lift'), tests.uid('alice'), 'Alice Row', 'back');
insert into public.session_exercises (id, session_id, user_id, exercise_id)
  values ('b0000000-0000-4000-8000-000000000001', tests.id('alice session'), tests.uid('alice'), tests.id('alice lift'));
insert into public.sets (session_exercise_id, session_id, user_id, exercise_id, reps, weight_kg, completed_at)
  values ('b0000000-0000-4000-8000-000000000001', tests.id('alice session'), tests.uid('alice'), tests.id('alice lift'), 8, 60, now());
insert into public.tags (id, user_id, name) values ('f0000000-0000-4000-8000-000000000001', tests.uid('alice'), 'Pull');
insert into public.session_tags (session_id, tag_id) values (tests.id('alice session'), 'f0000000-0000-4000-8000-000000000001');

insert into public.crews (id, name, owner_id) values (tests.id('alice crew'), 'Early Birds', tests.uid('alice'));
insert into public.crew_members (crew_id, user_id) values (tests.id('alice crew'), tests.uid('bob'));

insert into public.kudos (session_id, user_id) values (tests.id('bob session'), tests.uid('alice'));
insert into public.comments (session_id, user_id, body) values (tests.id('bob session'), tests.uid('alice'), 'Strong');
insert into public.messages (sender_id, recipient_id, body) values (tests.uid('alice'), tests.uid('bob'), 'gym?');
insert into public.messages (sender_id, recipient_id, body) values (tests.uid('bob'), tests.uid('alice'), 'yes');
insert into public.nudges (sender_id, recipient_id) values (tests.uid('bob'), tests.uid('alice'));
insert into public.device_tokens (user_id, token) values (tests.uid('alice'), repeat('ab', 32));
insert into public.reports (reporter_id, reported_user_id, reason) values (tests.uid('alice'), tests.uid('bob'), 'spam');

insert into storage.objects (bucket_id, name) values
  ('session-photos', tests.uid('alice') || '/' || tests.id('alice session') || '/start-back.jpg'),
  ('session-photos', tests.uid('alice') || '/' || tests.id('alice session') || '/end-back.jpg'),
  ('avatars',        tests.uid('alice') || '/avatar.jpg'),
  ('session-photos', tests.uid('bob')   || '/' || tests.id('bob session')   || '/start-back.jpg');

-- ---------------------------------------------------------------------------
-- Listing the files to delete
-- ---------------------------------------------------------------------------
select tests.login('alice');
select is((select count(*)::int from storage.objects where bucket_id = 'session-photos'
           and name like tests.uid('bob') || '/%'), 1,
  'alice can view bob''s photo (so the listing must filter it out)');
select results_eq(
  $$ select bucket_id, name from public.account_storage_objects() $$,
  format($$ values ('avatars'::text, %L::text), ('session-photos', %L), ('session-photos', %L) $$,
         tests.uid('alice') || '/avatar.jpg',
         tests.uid('alice') || '/' || tests.id('alice session') || '/end-back.jpg',
         tests.uid('alice') || '/' || tests.id('alice session') || '/start-back.jpg'),
  'the listing is exactly alice''s own files');

select tests.login('bob');
select is((select count(*)::int from public.account_storage_objects()), 1, 'bob''s listing is his one file');

select tests.logout();
select ok(not has_function_privilege('anon', 'public.account_storage_objects()', 'execute'),
  'signed-out clients can''t list files');

-- ---------------------------------------------------------------------------
-- Deleting the auth user (what auth.admin.deleteUser does)
-- ---------------------------------------------------------------------------
select cmp_ok(tests.rows_of(tests.uid('alice')), '>=', 15, 'alice has rows across the schema before deletion');
select lives_ok(format($$ delete from auth.users where id = %L $$, tests.uid('alice')), 'the auth user is deleted');
select is(tests.rows_of(tests.uid('alice')), 0, 'no row in public references alice afterwards');
select is((select count(*)::int from public.crews where id = tests.id('alice crew')), 0,
  'crews alice owned are deleted with her');
select is((select count(*)::int from public.sessions where user_id = tests.uid('bob')), 1,
  'bob''s session is untouched');

select * from finish();
rollback;
