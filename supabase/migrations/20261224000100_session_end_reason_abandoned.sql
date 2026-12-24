-- New end reason for sessions the server ends because the phone never came
-- back (see 20261224000200_session_integrity.sql). In its own migration:
-- Postgres can't use a new enum value in the transaction that adds it.
alter type public.session_end_reason add value if not exists 'abandoned';
