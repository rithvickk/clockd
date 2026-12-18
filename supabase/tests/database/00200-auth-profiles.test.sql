-- Sign-up creates the user's rows; profile and settings ownership.
begin;
select plan(14);

select tests.create_user('alice', '{"full_name": "Alice Lifter", "timezone": "America/Chicago"}');
select tests.create_user('bob', '{"timezone": "Not/AZone"}');

select is((select display_name from public.profiles where id = tests.uid('alice')), 'Alice Lifter',
  'sign-up creates a profile with the name from metadata');
select is((select timezone from public.user_preferences where user_id = tests.uid('alice')), 'America/Chicago',
  'sign-up stores the device time zone');
select is((select timezone from public.user_preferences where user_id = tests.uid('bob')), 'UTC',
  'an invalid time zone at sign-up falls back to UTC');
select ok(exists (select 1 from public.notification_settings where user_id = tests.uid('alice') and kudos),
  'sign-up creates notification settings, all on');

select tests.login('alice');

select lives_ok($$ update public.profiles set username = 'alice_lifts', home_gym = 'Iron Yard' where id = auth.uid() $$,
  'users can set their own username');
select throws_ok($$ update public.profiles set username = 'Alice Lifts' where id = auth.uid() $$,
  '23514', null, 'usernames must be lowercase letters, digits, _ or .');

update public.profiles set display_name = 'Hacked' where id = tests.uid('bob');
select tests.login('bob');
select isnt((select display_name from public.profiles where id = tests.uid('bob')), 'Hacked',
  'users cannot edit someone else''s profile');
select throws_ok($$ update public.profiles set username = 'alice_lifts' where id = auth.uid() $$,
  '23505', null, 'usernames are unique');
select throws_ok($$ update public.profiles set id = gen_random_uuid() where id = auth.uid() $$,
  '42501', null, 'profile ids cannot be changed');

select is((select count(*)::int from public.profiles), 2, 'users can read other profiles');
select is((select count(*)::int from public.user_preferences), 1, 'users only see their own preferences');
select is((select count(*)::int from public.notification_settings), 1, 'users only see their own notification settings');

select throws_ok($$ update public.user_preferences set timezone = 'Mars/Olympus' where user_id = auth.uid() $$,
  '22023', null, 'preferences reject unknown time zones');
select lives_ok($$ update public.user_preferences set timezone = 'Europe/London', weight_unit = 'kg' where user_id = auth.uid() $$,
  'users update their own preferences');

select * from finish();
rollback;
