# Clockd

A gym accountability app for iPhone. Snap a photo when you start and finish, log
what you lifted, keep your weekly streak, and stay accountable with friends
and crews.

## Repo layout

```
supabase/          Backend: Postgres schema, RLS policies, storage, auth config, tests
  migrations/
  tests/database/  pgTAP tests (privacy, ownership, social rules)
tools/db-test/     Runs the migrations + tests in PGlite, no Docker needed
docs/              Schema overview and decisions
ios/               SwiftUI app (from phase 2)
apps/              Earlier Expo + Node prototype; superseded by ios/ + supabase/
```

## Stack

- iOS 17+, Swift, SwiftUI; AVFoundation for dual-camera check-in photos; Core Location
- Supabase: Postgres, Auth (Sign in with Apple, email magic link), Storage,
  Realtime, Edge Functions (TypeScript) for APNs pushes

## Build phases

1. **Schema, RLS, auth** (done): see [docs/schema.md](docs/schema.md) and [supabase/README.md](supabase/README.md)
2. Solo workout flow: timer modes, rest timer, pause/resume, logging, offline saving
3. Stats, PR detection, streaks
4. Check-in photos (start and end, dual camera), location, upload, and sharing
5. Social: friends, crews, feed, presence, kudos, comments, messages, nudges, leaderboards
6. Push notifications and settings

## Test the backend

```bash
cd tools/db-test && npm install && npm test
```
