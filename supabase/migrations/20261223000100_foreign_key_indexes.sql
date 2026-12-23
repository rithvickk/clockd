-- Index every foreign key that didn't have one.
--
-- Postgres doesn't index the referencing side of a foreign key on its own.
-- Without these, deleting an account (which cascades from profiles) or deleting
-- a custom exercise scans each of these tables in full. The conventions test
-- (supabase/tests/database/00900-conventions.test.sql) now fails if a future
-- migration adds a foreign key without an index.

create index crews_owner on public.crews (owner_id);
create index session_pauses_user on public.session_pauses (user_id);
create index sets_exercise on public.sets (exercise_id);
create index personal_records_exercise on public.personal_records (exercise_id);
create index personal_records_set on public.personal_records (set_id);
create index messages_sender on public.messages (sender_id);
