-- Test helpers shared by the other test files (runs first, alphabetically).
-- Creates a `tests` schema in the local database only; never in a migration.
--
--   select tests.create_user('alice');            -- signs up a user (as postgres)
--   select tests.login('alice');                  -- act as alice (role authenticated)
--   select tests.logout();                        -- back to postgres
--   select tests.uid('alice');                    -- alice's id

create extension if not exists pgtap with schema extensions;
create schema if not exists tests;
grant usage on schema tests to anon, authenticated;

create table if not exists tests.users (name text primary key, id uuid not null);
grant select on tests.users to anon, authenticated;

create or replace function tests.create_user(p_name text, p_meta jsonb default '{}'::jsonb)
returns uuid
language plpgsql
as $$
declare
  new_id uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, raw_user_meta_data)
  values (new_id, p_name || '@clockd.test', p_meta);
  insert into tests.users (name, id) values (p_name, new_id);
  return new_id;
end;
$$;

create or replace function tests.uid(p_name text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select id from tests.users where name = p_name;
$$;

create or replace function tests.login(p_name text)
returns void
language plpgsql
as $$
declare
  user_id uuid := tests.uid(p_name);
begin
  if user_id is null then
    raise exception 'No test user named %', p_name;
  end if;
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', user_id, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end;
$$;

create or replace function tests.login_anon()
returns void
language plpgsql
as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
  execute 'set local role anon';
end;
$$;

create or replace function tests.logout()
returns void
language plpgsql
as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
end;
$$;

grant execute on all functions in schema tests to anon, authenticated;

select plan(1);
select pass('test helpers installed');
select * from finish();
