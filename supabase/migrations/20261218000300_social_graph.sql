-- Friendships, blocks, and crews, plus the relationship helpers RLS policies use.

-- ---------------------------------------------------------------------------
-- Friendships: one row per pair. Pending until the addressee accepts.
-- Decline, cancel, and unfriend all delete the row.
-- ---------------------------------------------------------------------------
create table public.friendships (
  id           uuid primary key default gen_random_uuid(),
  requester_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  status       public.friendship_status not null default 'pending',
  created_at   timestamptz not null default now(),
  responded_at timestamptz,
  check (requester_id <> addressee_id)
);
-- One friendship per pair, whichever direction it was requested in.
create unique index friendships_pair on public.friendships
  (least(requester_id, addressee_id), greatest(requester_id, addressee_id));
create index friendships_addressee on public.friendships (addressee_id, status);
create index friendships_requester on public.friendships (requester_id, status);

create table public.blocks (
  blocker_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index blocks_blocked on public.blocks (blocked_id);

-- ---------------------------------------------------------------------------
-- Crews: groups joined by invite code.
-- ---------------------------------------------------------------------------
create table public.crews (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(trim(name)) between 1 and 50),
  owner_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  invite_code text not null unique default private.random_code(8)
              check (invite_code ~ '^[A-Z2-9]{8}$'),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table public.crew_members (
  crew_id   uuid not null references public.crews (id) on delete cascade,
  user_id   uuid not null references public.profiles (id) on delete cascade,
  role      public.crew_role not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (crew_id, user_id)
);
create index crew_members_user on public.crew_members (user_id);
create unique index crew_members_one_owner on public.crew_members (crew_id) where role = 'owner';

create trigger crews_updated_at before update on public.crews
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- Relationship helpers (security definer: they read rows the caller can't).
-- ---------------------------------------------------------------------------
create function private.is_blocked(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.blocks
    where (blocker_id = a and blocked_id = b) or (blocker_id = b and blocked_id = a)
  );
$$;

create function private.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships
    where least(requester_id, addressee_id) = least(a, b)
      and greatest(requester_id, addressee_id) = greatest(a, b)
      and status = 'accepted'
  );
$$;

create function private.is_crew_member(p_crew_id uuid, p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.crew_members where crew_id = p_crew_id and user_id = p_user_id);
$$;

create function private.is_crew_owner(p_crew_id uuid, p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.crews where id = p_crew_id and owner_id = p_user_id);
$$;

revoke all on function private.is_blocked(uuid, uuid), private.are_friends(uuid, uuid),
  private.is_crew_member(uuid, uuid), private.is_crew_owner(uuid, uuid) from public;
grant execute on function private.is_blocked(uuid, uuid), private.are_friends(uuid, uuid),
  private.is_crew_member(uuid, uuid), private.is_crew_owner(uuid, uuid) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------------
create function private.friendship_responded()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'accepted' and old.status = 'pending' then
    new.responded_at := now();
  end if;
  return new;
end;
$$;

create trigger friendships_responded before update on public.friendships
  for each row execute function private.friendship_responded();

-- Blocking someone ends any friendship or pending request between the two.
create function private.on_block()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.friendships
  where least(requester_id, addressee_id) = least(new.blocker_id, new.blocked_id)
    and greatest(requester_id, addressee_id) = greatest(new.blocker_id, new.blocked_id);
  return new;
end;
$$;

create trigger blocks_end_friendship after insert on public.blocks
  for each row execute function private.on_block();

-- The creator becomes the crew's owner member.
create function private.on_crew_created()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.crew_members (crew_id, user_id, role) values (new.id, new.owner_id, 'owner');
  return new;
end;
$$;

create trigger crews_add_owner after insert on public.crews
  for each row execute function private.on_crew_created();

-- ---------------------------------------------------------------------------
-- RPC: join a crew by invite code. Non-members can't read crews, so joining
-- has to go through this function.
-- ---------------------------------------------------------------------------
create function public.join_crew(code text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  target public.crews;
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  select * into target from public.crews where invite_code = upper(trim(code));
  if target.id is null or private.is_blocked(target.owner_id, me) then
    raise exception 'Invalid invite code' using errcode = 'P0002';
  end if;
  insert into public.crew_members (crew_id, user_id) values (target.id, me)
    on conflict do nothing;
  return target.id;
end;
$$;

revoke all on function public.join_crew(text) from public, anon;
grant execute on function public.join_crew(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Grants and RLS
-- ---------------------------------------------------------------------------
alter table public.friendships  enable row level security;
alter table public.blocks       enable row level security;
alter table public.crews        enable row level security;
alter table public.crew_members enable row level security;

revoke all on public.friendships, public.blocks, public.crews, public.crew_members from anon, authenticated;

grant select, delete on public.friendships to authenticated;
grant insert (addressee_id) on public.friendships to authenticated;
grant update (status) on public.friendships to authenticated;

grant select, delete on public.blocks to authenticated;
grant insert (blocked_id) on public.blocks to authenticated;

grant select, delete on public.crews to authenticated;
grant insert (name) on public.crews to authenticated;
grant update (name, invite_code) on public.crews to authenticated;

grant select, delete on public.crew_members to authenticated;

-- Friendships
create policy "Parties read their friendships" on public.friendships
  for select to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id));

create policy "Users send friend requests" on public.friendships
  for insert to authenticated
  with check (
    requester_id = (select auth.uid())
    and status = 'pending'
    and not private.is_blocked(requester_id, addressee_id)
  );

create policy "Addressee accepts a pending request" on public.friendships
  for update to authenticated
  using (addressee_id = (select auth.uid()) and status = 'pending')
  with check (addressee_id = (select auth.uid()) and status = 'accepted');

create policy "Either party declines or removes" on public.friendships
  for delete to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id));

-- Blocks: only the blocker can see a block, so the blocked user isn't told.
create policy "Blockers read their blocks" on public.blocks
  for select to authenticated using (blocker_id = (select auth.uid()));
create policy "Users block others" on public.blocks
  for insert to authenticated with check (blocker_id = (select auth.uid()));
create policy "Blockers unblock" on public.blocks
  for delete to authenticated using (blocker_id = (select auth.uid()));

-- Crews
-- The owner check matters on insert: RETURNING runs before the trigger adds the owner as a member.
create policy "Members read their crews" on public.crews
  for select to authenticated
  using (owner_id = (select auth.uid()) or private.is_crew_member(id, (select auth.uid())));
create policy "Users create crews" on public.crews
  for insert to authenticated with check (owner_id = (select auth.uid()));
create policy "Owners edit their crews" on public.crews
  for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy "Owners delete their crews" on public.crews
  for delete to authenticated using (owner_id = (select auth.uid()));

-- Crew members
create policy "Members see fellow members" on public.crew_members
  for select to authenticated using (private.is_crew_member(crew_id, (select auth.uid())));
-- Members leave; owners remove others. Nobody removes the owner row (delete the crew instead).
create policy "Leave or remove members" on public.crew_members
  for delete to authenticated
  using (
    role <> 'owner'
    and (user_id = (select auth.uid()) or private.is_crew_owner(crew_id, (select auth.uid())))
  );

-- Profiles are readable by every signed-in user, except across a block.
create policy "Signed-in users read profiles" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or not private.is_blocked(id, (select auth.uid())));
