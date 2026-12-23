-- Conventions every migration must follow. These look at the catalog, not at
-- data, so they catch a mistake in a new table or function the day it's added.
begin;
select plan(6);

-- Every foreign key has an index starting with its columns, so cascading
-- deletes (account deletion) and joins don't scan whole tables.
select is_empty(
  $$ select c.conrelid::regclass::text || '.' || c.conname
     from pg_catalog.pg_constraint c
     where c.contype = 'f'
       and c.connamespace = 'public'::regnamespace
       and not exists (
         select 1 from pg_catalog.pg_index i
         where i.indrelid = c.conrelid
           and (i.indkey::int2[])[0:cardinality(c.conkey) - 1] @> c.conkey
           and (i.indkey::int2[])[0:cardinality(c.conkey) - 1] <@ c.conkey) $$,
  'every foreign key in public has an index'
);

-- Functions pin search_path, so a caller can't swap in their own tables or
-- operators (critical for security definer functions).
select is_empty(
  $$ select p.oid::regprocedure::text
     from pg_catalog.pg_proc p
     where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
       and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) s where s like 'search_path=%') $$,
  'every function in public and private sets search_path'
);

-- Signed-out clients can't call any function. Postgres grants execute to PUBLIC
-- by default, so every new function needs `revoke all ... from public, anon`.
select is_empty(
  $$ select p.oid::regprocedure::text
     from pg_catalog.pg_proc p
     where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
       and has_function_privilege('anon', p.oid, 'execute') $$,
  'anon cannot execute any function in public or private'
);

-- Policies read auth.uid() once per query, as (select auth.uid()), not once per row.
select is_empty(
  $$ select schemaname || '.' || tablename || ': ' || policyname
     from pg_catalog.pg_policies
     where schemaname in ('public', 'storage')
       and regexp_replace(coalesce(qual, '') || ' ' || coalesce(with_check, ''),
                          '\(\s*SELECT auth\.uid\(\) AS uid\s*\)', '', 'gi') ~* 'auth\.uid\(\)' $$,
  'policies wrap auth.uid() in a subquery'
);

-- Tables with updated_at keep it current with the trigger.
select is_empty(
  $$ select c.table_name::text
     from information_schema.columns c
     where c.table_schema = 'public' and c.column_name = 'updated_at'
       and not exists (
         select 1 from pg_catalog.pg_trigger t
         join pg_catalog.pg_proc p on p.oid = t.tgfoid
         where t.tgrelid = ('public.' || quote_ident(c.table_name))::regclass
           and p.proname = 'set_updated_at') $$,
  'every table with updated_at has the set_updated_at trigger'
);

-- Nothing in public is granted to PUBLIC (which would include anon).
select is_empty(
  $$ select table_name::text || ':' || privilege_type
     from information_schema.role_table_grants
     where grantee = 'PUBLIC' and table_schema = 'public' $$,
  'no table privileges in public are granted to PUBLIC'
);

select * from finish();
rollback;
