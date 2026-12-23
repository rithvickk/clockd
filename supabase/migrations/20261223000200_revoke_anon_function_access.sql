-- Signed-out clients can't execute any function.
--
-- The base migration revoked PUBLIC's execute on the private functions that
-- existed at that point, but every function created afterwards got Postgres's
-- default grant to PUBLIC (which includes anon) back. Those were all trigger
-- functions, which can't be called directly, so nothing leaked; this closes
-- the gap anyway. Trigger functions don't need EXECUTE to fire, and the helpers
-- that policies call keep their explicit grants to authenticated.
--
-- Postgres's default stays as is (changing it globally would also lock signed-in
-- users out of extension functions). Instead the conventions test fails if any
-- function in public or private is executable by anon, so each new function
-- must revoke from public, anon as the existing ones do.

revoke all on all functions in schema private from public, anon;
