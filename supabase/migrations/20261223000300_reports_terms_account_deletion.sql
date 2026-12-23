-- What the App Store requires of an app where people post to each other
-- (Guideline 1.2) and of any app with sign-up (Guideline 5.1.1(v)):
--
--   reports                    users report a user, session, comment, or message
--   accept_terms()             users agree to the terms before using social features
--   account_storage_objects()  lists a user's files so the delete-account
--                              Edge Function can remove them before the account

-- ---------------------------------------------------------------------------
-- Reports
-- ---------------------------------------------------------------------------
create type public.report_reason as enum (
  'spam', 'harassment', 'hate', 'nudity', 'violence', 'self_harm', 'impersonation', 'other'
);
create type public.report_status as enum ('open', 'actioned', 'dismissed');

-- One row per report. Reporting a session, comment, or message sets at most one
-- of those ids; reporting a person sets none. `reported_user_id` is always
-- filled by the server from the reported content, so it can't be forged.
-- Deleting the reported content or either account deletes the report.
create table public.reports (
  id               uuid primary key default gen_random_uuid(),
  reporter_id      uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  reported_user_id uuid not null references public.profiles (id) on delete cascade,
  session_id       uuid references public.sessions (id) on delete cascade,
  comment_id       uuid references public.comments (id) on delete cascade,
  message_id       uuid references public.messages (id) on delete cascade,
  reason           public.report_reason not null,
  details          text check (char_length(details) <= 1000),
  status           public.report_status not null default 'open',
  created_at       timestamptz not null default now(),
  reviewed_at      timestamptz,
  check (num_nonnulls(session_id, comment_id, message_id) <= 1),
  check (reporter_id <> reported_user_id)
);

comment on table public.reports is
  'User reports for moderation. Reviewed in the dashboard; see supabase/README.md.';

-- One report per reporter and target (23505 on a repeat).
create unique index reports_once on public.reports
  (reporter_id, reported_user_id, session_id, comment_id, message_id) nulls not distinct;
create index reports_reported_user on public.reports (reported_user_id);
create index reports_session on public.reports (session_id);
create index reports_comment on public.reports (comment_id);
create index reports_message on public.reports (message_id);
create index reports_open on public.reports (created_at) where status = 'open';

-- Fill reported_user_id from the content, and refuse content the reporter
-- can't see (42501, the same answer for content that doesn't exist, so
-- reports can't be used to probe for hidden sessions).
create function private.prepare_report()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_owner uuid;
  visible boolean;
begin
  if new.session_id is not null then
    select s.user_id, private.can_view_session_row(s.id, s.user_id, s.privacy, new.reporter_id)
      into target_owner, visible
      from public.sessions s where s.id = new.session_id;
  elsif new.comment_id is not null then
    select c.user_id, private.can_view_session_row(s.id, s.user_id, s.privacy, new.reporter_id)
                      and not private.is_blocked(c.user_id, new.reporter_id)
      into target_owner, visible
      from public.comments c join public.sessions s on s.id = c.session_id
      where c.id = new.comment_id;
  elsif new.message_id is not null then
    select m.sender_id, m.recipient_id = new.reporter_id
      into target_owner, visible
      from public.messages m where m.id = new.message_id;
  else
    -- Reporting a person: any profile (the foreign key checks it exists).
    target_owner := new.reported_user_id;
    visible := true;
  end if;

  if target_owner is null or not coalesce(visible, false) then
    raise exception 'You can''t report this' using errcode = '42501';
  end if;
  if target_owner = new.reporter_id then
    raise exception 'You can''t report yourself' using errcode = '23514';
  end if;

  new.reported_user_id := target_owner;
  new.status := 'open';
  new.reviewed_at := null;
  return new;
end;
$$;

revoke all on function private.prepare_report() from public, anon;

create trigger reports_prepare before insert on public.reports
  for each row execute function private.prepare_report();

alter table public.reports enable row level security;
revoke all on public.reports from anon, authenticated;
grant select on public.reports to authenticated;
grant insert (id, reported_user_id, session_id, comment_id, message_id, reason, details)
  on public.reports to authenticated;

-- Reporters see their own reports (so an insert can return the row); the
-- reported user never sees them. No updates or deletes from the app:
-- moderators review reports in the dashboard.
create policy "Reporters read their reports" on public.reports
  for select to authenticated using (reporter_id = (select auth.uid()));
create policy "Users file reports" on public.reports
  for insert to authenticated with check (reporter_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- Terms of use
-- ---------------------------------------------------------------------------
-- Set by the server when the user agrees, so it can't be backdated. Null until then.
alter table public.user_preferences add column terms_accepted_at timestamptz;

create function public.accept_terms()
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  accepted timestamptz;
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  update public.user_preferences
     set terms_accepted_at = coalesce(terms_accepted_at, now())
   where user_id = auth.uid()
  returning terms_accepted_at into accepted;
  return accepted;
end;
$$;

revoke all on function public.accept_terms() from public, anon;
grant execute on function public.accept_terms() to authenticated;

-- ---------------------------------------------------------------------------
-- Account deletion
-- ---------------------------------------------------------------------------
-- The caller's own files in the app's buckets. Runs as the caller, so storage
-- RLS applies too; the folder filter keeps out other people's photos the
-- caller is allowed to view. The delete-account Edge Function removes these
-- files, then deletes the auth user, and every table cascades from there.
create function public.account_storage_objects()
returns table (bucket_id text, name text)
language sql
stable
set search_path = ''
as $$
  select o.bucket_id, o.name
  from storage.objects o
  where o.bucket_id in ('session-photos', 'avatars')
    and split_part(o.name, '/', 1) = (select auth.uid())::text
  order by o.bucket_id, o.name;
$$;

revoke all on function public.account_storage_objects() from public, anon;
grant execute on function public.account_storage_objects() to authenticated;
