-- APNs device tokens. Notification settings live with the profile tables.

create table public.device_tokens (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade,
  token        text not null unique check (token ~ '^[0-9a-fA-F]{32,200}$'),
  environment  public.apns_environment not null default 'production',
  app_version  text check (char_length(app_version) <= 32),
  created_at   timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);
create index device_tokens_user on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;
revoke all on public.device_tokens from anon, authenticated;
grant select, delete on public.device_tokens to authenticated;

create policy "Users read their device tokens" on public.device_tokens
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Users remove their device tokens" on public.device_tokens
  for delete to authenticated using (user_id = (select auth.uid()));

-- Register (or move) a token. A phone that signs into another account keeps
-- its token, so the row is reassigned to the current user; that update can't
-- go through RLS because the old row belongs to someone else.
create function public.register_device_token(
  p_token text, p_environment public.apns_environment default 'production', p_app_version text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  insert into public.device_tokens (user_id, token, environment, app_version)
  values (auth.uid(), lower(p_token), p_environment, p_app_version)
  on conflict (token) do update
    set user_id = excluded.user_id,
        environment = excluded.environment,
        app_version = excluded.app_version,
        last_seen_at = now();
end;
$$;

revoke all on function public.register_device_token(text, public.apns_environment, text) from public, anon;
grant execute on function public.register_device_token(text, public.apns_environment, text) to authenticated;
