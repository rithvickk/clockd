-- Structural guarantees: no table is readable without RLS and a policy, and
-- signed-out clients get nothing.
begin;
select plan(8);

select is_empty(
  $$ select tablename::text from pg_catalog.pg_tables where schemaname = 'public' and not rowsecurity $$,
  'RLS is enabled on every table in public'
);

select is_empty(
  $$ select t.tablename::text from pg_catalog.pg_tables t
     where t.schemaname = 'public'
       and not exists (select 1 from pg_catalog.pg_policies p
                       where p.schemaname = 'public' and p.tablename = t.tablename and p.cmd in ('SELECT', 'ALL')) $$,
  'every table in public has a select policy'
);

select is_empty(
  $$ select table_name::text || ':' || privilege_type from information_schema.role_table_grants
     where grantee = 'anon' and table_schema = 'public' $$,
  'anon has no table privileges in public'
);

select is_empty(
  $$ select table_name::text || '.' || column_name from information_schema.column_privileges
     where grantee = 'anon' and table_schema = 'public' $$,
  'anon has no column privileges in public'
);

select ok(
  not has_function_privilege('anon', 'private.can_view_session(uuid)', 'execute')
  and not has_function_privilege('anon', 'private.are_friends(uuid, uuid)', 'execute'),
  'anon cannot call the private helpers'
);

select ok(
  not has_function_privilege('anon', 'public.join_crew(text)', 'execute'),
  'anon cannot join crews'
);

select tests.create_user('alice');
select tests.login_anon();
select throws_ok($$ select * from public.profiles $$, '42501', null, 'anon cannot read profiles');
select throws_ok($$ select * from public.sessions $$, '42501', null, 'anon cannot read sessions');

select * from finish();
rollback;
