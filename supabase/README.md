# Clockd backend (Supabase)

- `migrations/`: schema, RLS policies, storage buckets, exercise catalog
- `tests/database/`: pgTAP tests (privacy, ownership, social rules)
- `config.jsonc`: local stack config (auth providers, redirect URLs)

Schema overview: [docs/schema.md](../docs/schema.md).

## Run the database tests

**Without Docker** (fastest; runs the same migrations and test files in PGlite):

```bash
cd tools/db-test
npm install
npm test            # or: node run.mjs privacy   (filter by file name)
```

**Against the real local Supabase stack** (needs Docker Desktop):

```bash
npx supabase start          # first run downloads the images
npx supabase test db        # runs supabase/tests/database/*.sql with pg_prove
npx supabase db reset       # re-apply all migrations from scratch
```

Studio runs at http://127.0.0.1:54323 once the stack is up.

## Set up the hosted project

1. Create a project at https://supabase.com/dashboard (region near your users).
2. Link and push the schema:
   ```bash
   npx supabase login
   npx supabase link --project-ref <your-project-ref>
   npx supabase db push --remote   # without --remote it targets the local Docker stack
   ```
3. **Auth → URL Configuration**: set Site URL and add a redirect URL of
   `clockd://auth-callback`.
4. **Auth → Providers → Email**: enabled. Magic links work out of the box with
   Supabase's built-in mailer (rate-limited); add your own SMTP before launch.
5. **Auth → Providers → Apple**: enable it and put your app's bundle ID in
   **Client IDs**. The secret key is only needed for web sign-in, not the native app.
6. Note **Project URL** and the **publishable (anon) key** from Project Settings → API.
   The iOS app reads them from a git-ignored xcconfig (set up in phase 2). Never
   put the service-role key in the app.

## Deploy the Edge Functions

After a function changes on `main` (and once at the start):

```bash
npx supabase functions deploy delete-account
```

`SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` are provided
to functions automatically. Unit tests (needs [Deno](https://deno.com)):
`deno test supabase/functions/delete-account/`.

## Moderating reports

Apple expects reports to be acted on within 24 hours. Check daily in the
dashboard's SQL editor:

```sql
select r.id, r.created_at, r.reason, r.details,
       reporter.username as reporter, reported.username as reported,
       r.session_id, c.body as comment, m.body as message
from public.reports r
join public.profiles reporter on reporter.id = r.reporter_id
join public.profiles reported on reported.id = r.reported_user_id
left join public.comments c on c.id = r.comment_id
left join public.messages m on m.id = r.message_id
where r.status = 'open'
order by r.created_at;
```

To act: delete the offending row (comment, message, session), or ban the user
under **Authentication → Users → … → Ban user**. Then close the report:

```sql
update public.reports set status = 'actioned', reviewed_at = now() where id = '<id>';
-- or status = 'dismissed'
```

## Apple setup (needed before Sign in with Apple works)

Requires an Apple Developer account and a Mac with Xcode 16 or newer.

1. developer.apple.com → Certificates, IDs & Profiles → Identifiers → your App ID:
   enable **Sign in with Apple** and **Push Notifications**.
2. Copy `supabase/.env.example` to `supabase/.env` and set `CLOCKD_IOS_BUNDLE_ID`
   for the local stack.

## Conventions for new migrations

```bash
npx supabase migration new <name>
```

- Enable RLS on every new table and add explicit grants (`anon` gets nothing).
  `00100-rls-coverage.test.sql` fails if a table has no RLS or no select policy.
- Anything that decides visibility of a session goes through
  `private.can_view_session`, so the privacy rule stays in one place.
- Add tests to `tests/database/` for every new rule.
