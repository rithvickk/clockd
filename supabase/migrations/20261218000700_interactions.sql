-- Kudos, comments, direct messages, and nudges.

create table public.kudos (
  session_id uuid not null references public.sessions (id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (session_id, user_id)
);
create index kudos_user on public.kudos (user_id);

create table public.comments (
  id         uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.sessions (id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body       text not null check (char_length(trim(body)) between 1 and 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index comments_session on public.comments (session_id, created_at);
create index comments_user on public.comments (user_id);

-- 1-on-1 messages between friends.
create table public.messages (
  id           uuid primary key default gen_random_uuid(),
  sender_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  body         text not null check (char_length(trim(body)) between 1 and 2000),
  created_at   timestamptz not null default now(),
  read_at      timestamptz,
  -- Conversation key, so a thread is one index range regardless of direction.
  pair_low     uuid generated always as (least(sender_id, recipient_id)) stored,
  pair_high    uuid generated always as (greatest(sender_id, recipient_id)) stored,
  check (sender_id <> recipient_id)
);
create index messages_conversation on public.messages (pair_low, pair_high, created_at desc);
create index messages_unread on public.messages (recipient_id, created_at) where read_at is null;

-- One nudge per sender → recipient per day (the sender's local day).
create table public.nudges (
  id           uuid primary key default gen_random_uuid(),
  sender_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  sent_on      date not null,
  created_at   timestamptz not null default now(),
  check (sender_id <> recipient_id),
  unique (sender_id, recipient_id, sent_on)
);
create index nudges_recipient on public.nudges (recipient_id, created_at desc);

create function private.prepare_nudge()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  tz text;
begin
  select timezone into tz from public.user_preferences where user_id = new.sender_id;
  new.sent_on := (now() at time zone coalesce(tz, 'UTC'))::date;
  return new;
end;
$$;

create trigger nudges_prepare before insert on public.nudges
  for each row execute function private.prepare_nudge();

create trigger comments_updated_at before update on public.comments
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- Grants and RLS
-- ---------------------------------------------------------------------------
alter table public.kudos    enable row level security;
alter table public.comments enable row level security;
alter table public.messages enable row level security;
alter table public.nudges   enable row level security;

revoke all on public.kudos, public.comments, public.messages, public.nudges from anon, authenticated;

grant select, delete on public.kudos to authenticated;
grant insert (session_id) on public.kudos to authenticated;

grant select, delete on public.comments to authenticated;
grant insert (id, session_id, body) on public.comments to authenticated;
grant update (body) on public.comments to authenticated;

grant select on public.messages to authenticated;
grant insert (id, recipient_id, body) on public.messages to authenticated;
grant update (read_at) on public.messages to authenticated;

grant select on public.nudges to authenticated;
grant insert (recipient_id) on public.nudges to authenticated;

-- Kudos: on sessions you can see (not your own); hidden across blocks.
create policy "Read kudos on visible sessions" on public.kudos
  for select to authenticated
  using (private.can_view_session(session_id) and not private.is_blocked(user_id, (select auth.uid())));
create policy "Give kudos on others' visible sessions" on public.kudos
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and private.can_view_session(session_id)
    and not private.owns_session(session_id)
  );
create policy "Take back your kudos" on public.kudos
  for delete to authenticated using (user_id = (select auth.uid()));

-- Comments
create policy "Read comments on visible sessions" on public.comments
  for select to authenticated
  using (private.can_view_session(session_id) and not private.is_blocked(user_id, (select auth.uid())));
create policy "Comment on visible sessions" on public.comments
  for insert to authenticated
  with check (user_id = (select auth.uid()) and private.can_view_session(session_id));
create policy "Edit your comments" on public.comments
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Delete your comments, or any on your session" on public.comments
  for delete to authenticated
  using (user_id = (select auth.uid()) or private.owns_session(session_id));

-- Messages
create policy "Read your conversations" on public.messages
  for select to authenticated
  using ((select auth.uid()) in (sender_id, recipient_id));
create policy "Message friends" on public.messages
  for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and private.are_friends(sender_id, recipient_id)
    and not private.is_blocked(sender_id, recipient_id)
  );
create policy "Recipients mark messages read" on public.messages
  for update to authenticated
  using (recipient_id = (select auth.uid())) with check (recipient_id = (select auth.uid()));

-- Nudges
create policy "Read nudges you sent or received" on public.nudges
  for select to authenticated
  using ((select auth.uid()) in (sender_id, recipient_id));
create policy "Nudge friends" on public.nudges
  for insert to authenticated
  with check (sender_id = (select auth.uid()) and private.are_friends(sender_id, recipient_id));
