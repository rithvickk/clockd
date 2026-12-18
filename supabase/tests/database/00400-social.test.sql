-- Friend requests, blocks, crews, messages, and nudges.
begin;
select plan(35);

select tests.create_user(n) from unnest(array['alice', 'bob', 'cara', 'dan']) n;

-- ---------------------------------------------------------------------------
-- Friend requests
-- ---------------------------------------------------------------------------
select tests.login('alice');
select lives_ok($$ insert into public.friendships (addressee_id) values (tests.uid('bob')) $$,
  'alice sends bob a friend request');
select is((select requester_id from public.friendships), tests.uid('alice'), 'the requester is always the caller');
select throws_ok($$ insert into public.friendships (requester_id, addressee_id) values (tests.uid('cara'), tests.uid('dan')) $$,
  '42501', null, 'users cannot create requests on behalf of others');
select throws_ok($$ insert into public.friendships (addressee_id) values (tests.uid('alice')) $$,
  '23514', null, 'users cannot friend themselves');

update public.friendships set status = 'accepted';
select is((select status::text from public.friendships), 'pending', 'the requester cannot accept their own request');

select tests.login('bob');
select throws_ok($$ insert into public.friendships (addressee_id) values (tests.uid('alice')) $$,
  '23505', null, 'only one friendship row per pair, in either direction');
select lives_ok($$ update public.friendships set status = 'accepted' where requester_id = tests.uid('alice') $$,
  'the addressee accepts');
select ok((select status = 'accepted' and responded_at is not null from public.friendships), 'accepted requests record when');

select tests.login('cara');
select is((select count(*)::int from public.friendships), 0, 'others cannot see the friendship');
update public.friendships set status = 'pending';
delete from public.friendships;
select tests.login('alice');
select is((select count(*)::int from public.friendships where status = 'accepted'), 1, 'others cannot change or delete it');

-- Decline = delete.
select tests.login('cara');
insert into public.friendships (addressee_id) values (tests.uid('dan'));
select tests.login('dan');
delete from public.friendships where requester_id = tests.uid('cara');
select tests.login('cara');
select is((select count(*)::int from public.friendships), 0, 'the addressee can decline (delete) a request');

-- ---------------------------------------------------------------------------
-- Blocks
-- ---------------------------------------------------------------------------
select tests.login('bob');
insert into public.blocks (blocked_id) values (tests.uid('alice'));
select is((select count(*)::int from public.friendships), 0, 'blocking ends the friendship');
select tests.login('alice');
select is((select count(*)::int from public.blocks), 0, 'the blocked user cannot see the block');
select is((select count(*)::int from public.profiles where id = tests.uid('bob')), 0,
  'the blocked user cannot see the blocker''s profile');
select throws_ok($$ insert into public.friendships (addressee_id) values (tests.uid('bob')) $$,
  '42501', null, 'the blocked user cannot send a friend request');
select tests.login('bob');
select throws_ok($$ insert into public.friendships (addressee_id) values (tests.uid('alice')) $$,
  '42501', null, 'the blocker cannot send one either until they unblock');
delete from public.blocks;
select lives_ok($$ insert into public.friendships (addressee_id) values (tests.uid('alice')) $$,
  'after unblocking, requests work again');
select tests.login('alice');
update public.friendships set status = 'accepted' where requester_id = tests.uid('bob');

-- ---------------------------------------------------------------------------
-- Crews
-- ---------------------------------------------------------------------------
select tests.login('alice');
insert into public.crews (name) values ('Dawn Patrol');
select is((select role::text from public.crew_members where user_id = auth.uid()), 'owner',
  'the creator becomes the owner member');
select matches((select invite_code from public.crews), '^[A-Z2-9]{8}$', 'crews get an 8-character invite code');
create temp table code on commit drop as select invite_code from public.crews;
grant select on code to authenticated;

select tests.login('dan');
select is((select count(*)::int from public.crews), 0, 'non-members cannot see the crew');
select throws_ok($$ select public.join_crew('NOPE2345') $$, 'P0002', null, 'a wrong invite code is rejected');
select lives_ok($$ select public.join_crew((select lower(invite_code) from code)) $$, 'joining by code (any case) works');
select is((select count(*)::int from public.crew_members), 2, 'members see fellow members');

select tests.login('cara');
select public.join_crew((select invite_code from code));
delete from public.crew_members where user_id = tests.uid('dan');
select tests.login('alice');
select is((select count(*)::int from public.crew_members), 3, 'members cannot remove other members');
delete from public.crew_members where user_id = tests.uid('alice');
select is((select count(*)::int from public.crew_members where role = 'owner'), 1, 'the owner row cannot be removed');
delete from public.crew_members where user_id = tests.uid('dan');
select is((select count(*)::int from public.crew_members), 2, 'the owner can remove a member');

select tests.login('cara');
update public.crews set name = 'Taken Over';
select tests.login('alice');
select is((select name from public.crews), 'Dawn Patrol', 'only the owner can rename the crew');

-- ---------------------------------------------------------------------------
-- Messages (friends only)
-- ---------------------------------------------------------------------------
select tests.login('alice');
select lives_ok($$ insert into public.messages (recipient_id, body) values (tests.uid('bob'), 'gym at 6?') $$,
  'friends can message each other');
select throws_ok($$ insert into public.messages (recipient_id, body) values (tests.uid('cara'), 'hey') $$,
  '42501', null, 'non-friends cannot be messaged');
update public.messages set read_at = now();
select tests.login('bob');
select ok((select read_at is null from public.messages), 'the sender cannot mark their message read');
update public.messages set read_at = now();
select ok((select read_at is not null from public.messages), 'the recipient marks it read');
select tests.login('cara');
select is((select count(*)::int from public.messages), 0, 'other users cannot read the conversation');

-- ---------------------------------------------------------------------------
-- Nudges: friends only, once per day per friend
-- ---------------------------------------------------------------------------
select tests.login('alice');
select lives_ok($$ insert into public.nudges (recipient_id) values (tests.uid('bob')) $$, 'alice nudges bob');
select throws_ok($$ insert into public.nudges (recipient_id) values (tests.uid('bob')) $$,
  '23505', null, 'only one nudge per friend per day');
select throws_ok($$ insert into public.nudges (recipient_id) values (tests.uid('cara')) $$,
  '42501', null, 'non-friends cannot be nudged');

select * from finish();
rollback;
