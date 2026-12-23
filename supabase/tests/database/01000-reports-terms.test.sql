-- Reports and terms of use.
--
-- alice reports things; bob is her friend; dan is bob's friend, blocked by alice;
-- cara is a stranger.
-- bob owns a friends session (with a comment from bob and one from dan) and a
-- private session. bob messaged alice and dan.
begin;
select plan(27);

select tests.create_user(n) from unnest(array['alice', 'bob', 'cara', 'dan']) n;

create function tests.id(label text) returns uuid language sql immutable as $$
  select case label
    when 'shared'      then 'a0000000-0000-4000-8000-000000000001'::uuid
    when 'private'     then 'a0000000-0000-4000-8000-000000000002'::uuid
    when 'bob comment' then 'c0000000-0000-4000-8000-000000000001'::uuid
    when 'dan comment' then 'c0000000-0000-4000-8000-000000000002'::uuid
    when 'to alice'    then 'd0000000-0000-4000-8000-000000000001'::uuid
    when 'to dan'      then 'd0000000-0000-4000-8000-000000000002'::uuid
  end
$$;

-- ---------------------------------------------------------------------------
-- Fixture (as postgres)
-- ---------------------------------------------------------------------------
insert into public.friendships (requester_id, addressee_id, status) values
  (tests.uid('alice'), tests.uid('bob'), 'accepted'),
  (tests.uid('dan'), tests.uid('bob'), 'accepted');
insert into public.blocks (blocker_id, blocked_id) values (tests.uid('alice'), tests.uid('dan'));

insert into public.sessions (id, user_id, status, started_at, ended_at, end_reason, active_seconds, timezone, privacy,
                             start_photo_path, start_photo_taken_at, end_photo_path, end_photo_taken_at)
select tests.id(label), tests.uid('bob'), 'completed', now() - interval '2 hours', now() - interval '1 hour',
       'user', 3000, 'UTC', privacy::public.privacy_level,
       tests.uid('bob') || '/' || tests.id(label) || '/start-back.jpg', now() - interval '2 hours',
       tests.uid('bob') || '/' || tests.id(label) || '/end-back.jpg', now() - interval '1 hour'
from (values ('shared', 'friends'), ('private', 'private')) v(label, privacy);

insert into public.comments (id, session_id, user_id, body) values
  (tests.id('bob comment'), tests.id('shared'), tests.uid('bob'), 'Leg day'),
  (tests.id('dan comment'), tests.id('shared'), tests.uid('dan'), 'Nice');

insert into public.messages (id, sender_id, recipient_id, body) values
  (tests.id('to alice'), tests.uid('bob'), tests.uid('alice'), 'hey'),
  (tests.id('to dan'),   tests.uid('bob'), tests.uid('dan'),   'hey');

-- ---------------------------------------------------------------------------
-- Filing reports
-- ---------------------------------------------------------------------------
select tests.login('alice');

-- The app may send reported_user_id; for content the server overwrites it.
select lives_ok(
  format($$ insert into public.reports (id, session_id, reported_user_id, reason)
            values ('e0000000-0000-4000-8000-000000000001', %L, %L, 'spam') $$,
         tests.id('shared'), tests.uid('cara')),
  'a friend''s session can be reported');
select is((select reported_user_id from public.reports where id = 'e0000000-0000-4000-8000-000000000001'),
  tests.uid('bob'), 'the reported user is the session owner, whatever the app sent');
select is((select status::text from public.reports where id = 'e0000000-0000-4000-8000-000000000001'),
  'open', 'new reports are open');

select throws_ok(
  format($$ insert into public.reports (session_id, reason) values (%L, 'spam') $$, tests.id('private')),
  '42501', null, 'a session you can''t see can''t be reported');
select throws_ok(
  $$ insert into public.reports (session_id, reason) values ('a0000000-0000-4000-8000-0000000000ff', 'spam') $$,
  '42501', null, 'a session that doesn''t exist gets the same answer');

select lives_ok(
  format($$ insert into public.reports (comment_id, reason, details) values (%L, 'harassment', 'Rude') $$,
         tests.id('bob comment')),
  'a visible comment can be reported');
select is((select reported_user_id from public.reports where comment_id = tests.id('bob comment')),
  tests.uid('bob'), 'the reported user is the comment author');
select throws_ok(
  format($$ insert into public.reports (comment_id, reason) values (%L, 'spam') $$, tests.id('dan comment')),
  '42501', null, 'a comment hidden by a block can''t be reported');

select lives_ok(
  format($$ insert into public.reports (message_id, reason) values (%L, 'harassment') $$, tests.id('to alice')),
  'a message you received can be reported');
select is((select reported_user_id from public.reports where message_id = tests.id('to alice')),
  tests.uid('bob'), 'the reported user is the sender');
select throws_ok(
  format($$ insert into public.reports (message_id, reason) values (%L, 'spam') $$, tests.id('to dan')),
  '42501', null, 'someone else''s message can''t be reported');

select lives_ok(
  format($$ insert into public.reports (reported_user_id, reason) values (%L, 'impersonation') $$, tests.uid('cara')),
  'a person can be reported');

select throws_ok(
  format($$ insert into public.reports (session_id, reason) values (%L, 'other') $$, tests.id('shared')),
  '23505', null, 'reporting the same thing twice is a duplicate');
select throws_ok(
  format($$ insert into public.reports (reported_user_id, reason) values (%L, 'other') $$, tests.uid('alice')),
  '23514', null, 'you can''t report yourself');
select throws_ok(
  format($$ insert into public.reports (session_id, comment_id, reason) values (%L, %L, 'other') $$,
         tests.id('shared'), tests.id('bob comment')),
  '23514', null, 'a report has at most one target');
select throws_ok(
  format($$ insert into public.reports (reported_user_id, reason, status) values (%L, 'other', 'dismissed') $$,
         tests.uid('bob')),
  '42501', null, 'the app can''t set a report''s status');
select throws_ok(
  $$ update public.reports set status = 'dismissed' $$,
  '42501', null, 'the app can''t change a report');
select throws_ok(
  $$ delete from public.reports $$,
  '42501', null, 'the app can''t delete a report');

select is((select count(*)::int from public.reports), 4, 'reporters see their own reports');

select tests.login('bob');
select is((select count(*)::int from public.reports), 0, 'the reported user never sees reports about them');

select tests.login_anon();
select throws_ok(
  format($$ insert into public.reports (reported_user_id, reason) values (%L, 'spam') $$, tests.uid('bob')),
  '42501', null, 'signed-out clients can''t report');

select tests.logout();
select is((select count(*)::int from public.reports where status = 'open'), 4,
  'moderators (dashboard, bypassing RLS) see every open report');

-- ---------------------------------------------------------------------------
-- Terms
-- ---------------------------------------------------------------------------
update public.user_preferences set terms_accepted_at = '2026-01-01 00:00+00' where user_id = tests.uid('bob');

select tests.login('alice');
select is((select terms_accepted_at from public.user_preferences), null, 'terms start unaccepted');
select is(public.accept_terms(), now(), 'accepting records the server time');
select throws_ok(
  $$ update public.user_preferences set terms_accepted_at = '2020-01-01' $$,
  '42501', null, 'the app can''t write the acceptance time itself');

select tests.login('bob');
select is(public.accept_terms(), '2026-01-01 00:00+00'::timestamptz, 'accepting again keeps the first time');

select tests.logout();
select ok(not has_function_privilege('anon', 'public.accept_terms()', 'execute'),
  'signed-out clients can''t accept terms');

select * from finish();
rollback;
