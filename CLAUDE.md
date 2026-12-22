# Clockd

Gym accountability app for iPhone: start and end check-in photos, workout
logging, weekly streaks, friends and crews. SwiftUI app + Supabase backend.
Read `README.md` for the product and roadmap.

## Who owns what

Two people work in this repo, each with their own AI assistant. Stay in your lane.

| Area | Owner | Folders |
|---|---|---|
| Backend | Rithvick | `supabase/`, `tools/db-test/`, `docs/schema.md`, `docs/frontend-prompt.md` |
| iOS app | Pouyan | `ios/` |

- Don't edit the other person's folders. If you need a change there, stop and
  say what's needed so it can be passed on.
- `apps/` is an old Expo/React Native prototype. It is **not** the app. Don't
  read it for guidance, build on it, or copy from it.

## The contract

`docs/frontend-prompt.md` is the agreement between the app and the database:
table and column names, enum values, storage paths, sync rules, error codes.

- iOS: build against it exactly. Never invent tables, columns, RPCs, or storage
  paths. If something is missing, stop and say so.
- Backend: every schema change updates `frontend-prompt.md` (and `docs/schema.md`)
  in the same pull request.
- If the doc and `supabase/migrations/` disagree, the migrations win; fix the doc.

## Git workflow

- Never commit to `main` directly. Start from an up-to-date main:
  `git pull origin main`, then `git switch -c <area>/<short-name>`
  (e.g. `backend/auto-end`, `ios/workout-screen`).
- Push the branch and open a pull request into `main`; the other person
  glances at it before merging.
- Write real commit messages that say what changed (not "commit" or "wip").
- Before staging, run `git status` and check that only intended files are included.

## Secrets

Never commit keys. The iOS app reads `SUPABASE_URL` and
`SUPABASE_PUBLISHABLE_KEY` from `ios/Config/Secrets.xcconfig` (git-ignored).
`supabase/.env` is git-ignored too. The service-role key never goes in the app.

## Backend rules

- Schema changes are **new** migrations: `npx supabase migration new <name>`.
  Never edit a migration that's already on `main`.
- Every table gets RLS, explicit grants (`anon` gets nothing), and a select
  policy. Session visibility goes through `private.can_view_session`.
- Every new rule gets a pgTAP test in `supabase/tests/database/`.
- Run the tests before every PR: `cd tools/db-test && npm install && npm test`
  (no Docker needed). They must all pass.
- After a migration is merged, apply it to the hosted project with
  `npx supabase db push --remote` (without `--remote` the CLI targets a local Docker stack).
- Stats, streaks, PRs, feed, and leaderboards are computed in Postgres, never
  on the phone.

## iOS rules

- Swift, SwiftUI, iOS 17+, async/await, `@Observable`; `supabase-swift` for the backend.
- Map columns with explicit `CodingKeys`. Nullable columns are optionals.
- Never send `user_id`, `owner_id`, `requester_id`, `sender_id`, `created_at`,
  `updated_at`, or `total_seconds`.
- Offline first: every write goes through the sync queue; creates are inserts
  with `ignoreDuplicates`, changes are updates by `id`. Retry only network
  errors, 5xx, and 429; Postgres errors are permanent.
- Nobody on the team has a Mac: GitHub Actions compiles the app on every pull
  request that touches `ios/` (`.github/workflows/ios-build.yml`). The PR's
  **iOS build** check must be green before merging. Its run page lists every
  error and warning; fix them from that list.
- Build with no warnings. The camera and Screen Time don't work in the
  Simulator; test those on a device.

## Build phases

1. Schema, RLS, auth (done)
2. Solo workouts: timer modes, rest timer, pause/resume, logging, offline sync,
   app blocking during workouts (Screen Time)
3. Stats, PR detection, streaks
4. Check-in photo polish, location, sharing
5. Social: feed, presence, kudos, comments, messages, nudges, leaderboards
6. Push notifications

Finish a phase, then stop so both people can test it before starting the next.
