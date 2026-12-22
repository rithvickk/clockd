# Clockd

[![iOS build](https://github.com/rithvickk/clockd/actions/workflows/ios-build.yml/badge.svg)](https://github.com/rithvickk/clockd/actions/workflows/ios-build.yml)

**Show up. Clock in. Prove it.**

Clockd is a gym accountability app for iPhone. You snap a photo when you start
your workout and another when you finish, log what you lifted, and keep a
weekly streak alive, with your friends and crews keeping you honest.

> 🚧 **Work in progress.** The backend schema and privacy rules are built and
> tested; the iOS app and the rest of the features are under active development.
> See the [roadmap](#roadmap).

## Features

| | Feature | Status |
|---|---|---|
| 📸 | **Check-in photos**: a photo at the start and end of every workout (back camera + front selfie) | Backend ready · app in progress |
| 📍 | **Workout location**: recorded at start and end, only visible to you | Backend ready · app in progress |
| ⏱️ | **Timer modes**: stopwatch, countdown, and work/rest intervals, plus a one-tap rest timer | Backend ready · app in progress |
| 🏋️ | **Workout log**: exercises, sets, reps, and weight (kg or lb) from a 110-exercise catalog or your own | Backend ready · app in progress |
| 🏆 | **Personal records**: heaviest lift per rep count and estimated 1-rep max, flagged automatically | Planned |
| 🔥 | **Weekly streaks**: hit your goal (default 3 sessions of 30+ minutes) every week | Planned |
| 📊 | **Stats**: time and volume by day, week, month, and all time; by tag and muscle group; calendar heatmap; progress per exercise | Planned |
| 👥 | **Friends and crews**: friend requests, crews with invite codes, blocking | Backend ready · app in progress |
| 📰 | **Feed**: friends' and crews' workouts, with kudos and comments | Planned |
| 🟢 | **Live now**: see which friends are training right now | Planned |
| 👋 | **Nudges and messages**: poke a friend to get to the gym (once a day), or message them | Backend ready · app in progress |
| 🥇 | **Crew leaderboards**: weekly active minutes and total volume | Planned |
| 🔔 | **Notifications**: kudos, comments, messages, nudges, friends starting a workout, streak reminders, each one toggleable | Planned |
| 🔒 | **Privacy per workout**: private, friends, or selected crews, enforced by the database | ✅ Done |
| 📶 | **Works offline**: workouts are saved on the phone first and sync when you're back online | App in progress |

## Tech stack

- **iOS**: Swift, SwiftUI (iOS 17+), AVFoundation, Core Location
- **Backend**: [Supabase](https://supabase.com): Postgres with row-level
  security, Auth (Sign in with Apple, email magic link), Storage, Realtime,
  and Edge Functions (TypeScript) for push notifications
- **Testing**: pgTAP database tests, runnable without Docker through
  [PGlite](https://pglite.dev)

## Repository layout

```
supabase/
  migrations/         database schema, RLS policies, storage buckets, exercise catalog
  tests/database/     pgTAP tests: privacy, ownership, social rules (139 assertions)
  config.jsonc        local Supabase config (auth providers, redirects)
tools/db-test/        runs the migrations and tests in PGlite (no Docker)
docs/
  architecture.md     how the pieces fit together, and why
  schema.md           tables, privacy model, storage layout, indexes
  frontend-prompt.md  the backend contract the iOS app is built against
```

The SwiftUI app will live in `ios/`.

## Getting started

### Run the backend tests (no Docker needed)

```bash
cd tools/db-test
npm install
npm test
```

### Run Supabase locally (needs Docker Desktop)

```bash
npx supabase start       # Postgres, Auth, Storage, Studio on localhost
npx supabase test db     # same tests against the real stack
```

Hosted setup, Sign in with Apple, and magic-link configuration:
[supabase/README.md](supabase/README.md).

### iOS app

Requires a Mac with Xcode 16+. Supabase keys go in a git-ignored
`ios/Config/Secrets.xcconfig` (never commit it).

## Roadmap and phases 

- [x] **Phase 1: Foundation.** Schema, row-level security, storage, auth config, database tests
- [ ] **Phase 2: Solo workouts.** Check-in photos, timer modes, rest timer, pause/resume, logging, offline sync
- [ ] **Phase 3: Progress.** Stats, PR detection, streaks (with time zone edge-case tests)
- [ ] **Phase 4: Check-ins.** Photo capture polish, location, upload, sharing to Photos and the share sheet
- [ ] **Phase 5: Social.** Feed, live presence, kudos, comments, messages, nudges, crew leaderboards
- [ ] **Phase 6: Notifications.** APNs push via Edge Functions, notification settings

## Privacy

Privacy rules live in the database, not the app. A private workout can't
show up in anyone else's feed, leaderboard, or stats, even if the app has a bug.
Exact locations are only ever visible to their owner. The test suite proves
these rules from the point of view of a friend, a crewmate, a stranger, and a
blocked user. Details: [docs/schema.md](docs/schema.md#privacy-rule).
