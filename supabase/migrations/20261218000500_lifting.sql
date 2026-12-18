-- Exercise catalog, what was done in each session, and personal records.
-- Weights are stored in kilograms; the app converts for display.

create table public.exercises (
  id                uuid primary key default gen_random_uuid(),
  -- Null for the built-in catalog; set for a user's custom exercise.
  owner_id          uuid default auth.uid() references public.profiles (id) on delete cascade,
  name              text not null check (char_length(trim(name)) between 1 and 80),
  primary_muscle    public.muscle_group not null,
  secondary_muscles public.muscle_group[] not null default '{}',
  equipment         public.equipment_type not null default 'other',
  -- Bodyweight movements count reps; weight is optional added load.
  is_bodyweight     boolean not null default false,
  created_at        timestamptz not null default now()
);
-- Names are unique within the catalog and within each user's custom list.
create unique index exercises_owner_name on public.exercises (owner_id, lower(name)) nulls not distinct;

create table public.session_exercises (
  id          uuid primary key default gen_random_uuid(),
  session_id  uuid not null references public.sessions (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,  -- copied from the session
  exercise_id uuid not null references public.exercises (id) on delete restrict,
  position    smallint not null default 0 check (position >= 0),
  notes       text check (char_length(notes) <= 1000),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index session_exercises_session on public.session_exercises (session_id, position);
-- Progress chart per exercise.
create index session_exercises_user_exercise on public.session_exercises (user_id, exercise_id);
create index session_exercises_exercise on public.session_exercises (exercise_id);

create table public.sets (
  id                  uuid primary key default gen_random_uuid(),
  session_exercise_id uuid not null references public.session_exercises (id) on delete cascade,
  session_id          uuid not null references public.sessions (id) on delete cascade,      -- copied
  user_id             uuid not null references public.profiles (id) on delete cascade,      -- copied
  exercise_id         uuid not null references public.exercises (id) on delete restrict,    -- copied
  position            smallint not null default 0 check (position >= 0),
  reps                smallint check (reps between 0 and 1000),
  weight_kg           numeric(6, 2) check (weight_kg between 0 and 1500),
  rpe                 numeric(3, 1) check (rpe between 1 and 10),
  duration_seconds    integer check (duration_seconds between 0 and 86400),
  distance_m          numeric(9, 2) check (distance_m >= 0),
  is_warmup           boolean not null default false,
  completed_at        timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
create index sets_session_exercise on public.sets (session_exercise_id, position);
create index sets_session on public.sets (session_id);
-- Stats and PR lookups by user/exercise over time.
create index sets_user_exercise_time on public.sets (user_id, exercise_id, completed_at);

-- Written only by the server when a set beats the previous best (phase 3).
create table public.personal_records (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references public.profiles (id) on delete cascade,
  exercise_id       uuid not null references public.exercises (id) on delete cascade,
  session_id        uuid not null references public.sessions (id) on delete cascade,
  set_id            uuid not null references public.sets (id) on delete cascade,
  kind              public.pr_kind not null,
  -- For heaviest_for_reps: the rep count. Null for estimated_1rm.
  reps              smallint,
  value_kg          numeric(7, 2) not null,
  previous_value_kg numeric(7, 2),
  achieved_at       timestamptz not null,
  created_at        timestamptz not null default now(),
  check ((kind = 'heaviest_for_reps') = (reps is not null))
);
create index personal_records_lookup on public.personal_records (user_id, exercise_id, kind, reps, achieved_at desc);
create index personal_records_session on public.personal_records (session_id);

-- ---------------------------------------------------------------------------
-- Triggers: copy ownership down from the parent so it can't be forged and so
-- stats can filter by user without joins.
-- ---------------------------------------------------------------------------
create function private.prepare_session_exercise()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  select user_id into new.user_id from public.sessions where id = new.session_id;
  if tg_op = 'UPDATE' and (new.session_id <> old.session_id) then
    raise exception 'session_id cannot change' using errcode = '22023';
  end if;
  return new;
end;
$$;

create trigger session_exercises_prepare before insert or update on public.session_exercises
  for each row execute function private.prepare_session_exercise();
create trigger session_exercises_updated_at before update on public.session_exercises
  for each row execute function private.set_updated_at();

create function private.prepare_set()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  select se.session_id, se.user_id, se.exercise_id
    into new.session_id, new.user_id, new.exercise_id
  from public.session_exercises se where se.id = new.session_exercise_id;
  return new;
end;
$$;

create trigger sets_prepare before insert or update on public.sets
  for each row execute function private.prepare_set();
create trigger sets_updated_at before update on public.sets
  for each row execute function private.set_updated_at();

-- Changing a session_exercise's exercise moves its sets with it.
create function private.sync_set_exercise()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.sets set exercise_id = new.exercise_id where session_exercise_id = new.id;
  return new;
end;
$$;

create trigger session_exercises_sync_sets after update of exercise_id on public.session_exercises
  for each row when (old.exercise_id is distinct from new.exercise_id)
  execute function private.sync_set_exercise();

-- ---------------------------------------------------------------------------
-- Grants and RLS
-- ---------------------------------------------------------------------------
alter table public.exercises         enable row level security;
alter table public.session_exercises enable row level security;
alter table public.sets              enable row level security;
alter table public.personal_records  enable row level security;

revoke all on public.exercises, public.session_exercises, public.sets, public.personal_records
  from anon, authenticated;

grant select, delete on public.exercises to authenticated;
grant insert (id, name, primary_muscle, secondary_muscles, equipment, is_bodyweight)
  on public.exercises to authenticated;
grant update (name, primary_muscle, secondary_muscles, equipment, is_bodyweight) on public.exercises to authenticated;

grant select, delete on public.session_exercises to authenticated;
grant insert (id, session_id, exercise_id, position, notes) on public.session_exercises to authenticated;
grant update (exercise_id, position, notes) on public.session_exercises to authenticated;

grant select, delete on public.sets to authenticated;
grant insert (id, session_exercise_id, position, reps, weight_kg, rpe, duration_seconds, distance_m,
              is_warmup, completed_at)
  on public.sets to authenticated;
grant update (position, reps, weight_kg, rpe, duration_seconds, distance_m, is_warmup, completed_at)
  on public.sets to authenticated;

grant select on public.personal_records to authenticated;

-- Exercises: the catalog, your own, and custom ones that appear in sessions you can see.
create policy "Read catalog, own, and visible custom exercises" on public.exercises
  for select to authenticated
  using (
    owner_id is null
    or owner_id = (select auth.uid())
    or exists (select 1 from public.session_exercises se
               where se.exercise_id = exercises.id and private.can_view_session(se.session_id))
  );
create policy "Users add custom exercises" on public.exercises
  for insert to authenticated with check (owner_id = (select auth.uid()));
create policy "Users edit their custom exercises" on public.exercises
  for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy "Users delete their custom exercises" on public.exercises
  for delete to authenticated using (owner_id = (select auth.uid()));

-- Session exercises and sets follow the session's visibility; only the owner writes.
create policy "Read exercises of visible sessions" on public.session_exercises
  for select to authenticated using (private.can_view_session(session_id));
create policy "Owners log exercises" on public.session_exercises
  for insert to authenticated
  with check (
    private.owns_session(session_id)
    and exists (select 1 from public.exercises e
                where e.id = exercise_id and (e.owner_id is null or e.owner_id = (select auth.uid())))
  );
create policy "Owners edit logged exercises" on public.session_exercises
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and exists (select 1 from public.exercises e
                where e.id = exercise_id and (e.owner_id is null or e.owner_id = (select auth.uid())))
  );
create policy "Owners delete logged exercises" on public.session_exercises
  for delete to authenticated using (user_id = (select auth.uid()));

create policy "Read sets of visible sessions" on public.sets
  for select to authenticated using (private.can_view_session(session_id));
create policy "Owners log sets" on public.sets
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "Owners edit sets" on public.sets
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Owners delete sets" on public.sets
  for delete to authenticated using (user_id = (select auth.uid()));

create policy "Read PRs of visible sessions" on public.personal_records
  for select to authenticated using (private.can_view_session(session_id));
