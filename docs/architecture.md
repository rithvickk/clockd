# Architecture

```
┌──────────────────────────┐          ┌───────────────────────────────────────┐
│  iOS app (SwiftUI)       │          │  Supabase                             │
│                          │  HTTPS   │                                       │
│  Camera ─ check-in photos├─────────►│  Auth      Sign in with Apple,        │
│  Core Location           │          │            email magic link           │
│  Timer (start + pauses)  │          │  Postgres  tables + RLS (privacy)     │
│  Local queue (offline) ──┼─────────►│            stats/streak functions     │
│                          │          │  Storage   session-photos, avatars    │
│                          │◄─────────┤  Realtime  presence, messages         │
│                          │   APNs   │  Edge Fns  push notifications         │
└──────────────────────────┘◄─────────┴───────────────────────────────────────┘
```

## Principles

**The database enforces the rules.** Privacy, ownership, and data integrity
live in Postgres (row-level security, constraints, triggers), not in the app.
A bug in a client can't leak a private session or write someone else's data.
Every rule has a pgTAP test in `supabase/tests/database/`.

**One privacy rule.** Whether a user can see a session, and everything attached
to it (sets, PRs, comments, kudos, photos), is decided by a single function,
`private.can_view_session`. See [schema.md](schema.md#privacy-rule).

**Offline first.** Gyms have bad signal. The app writes to a local queue first,
generates its own UUIDs, and syncs when it can: creates are idempotent inserts,
changes are updates by id, and photos stay on disk until uploaded.

**Server-computed stats.** Totals, streaks, PRs, the feed, and leaderboards
are computed in Postgres, so every device shows the same numbers.

**Time is measured, not ticked.** A session stores its start time and its pauses;
active time is derived from them, so locking the phone or killing the app
doesn't lose time.

## Check-ins

Every workout starts and ends with a photo, taken with the back camera plus a
simultaneous front selfie on devices that support it. The start photo is
required to begin and the end photo to finish. The location is recorded at
start and end too, but exact coordinates are only visible to the owner;
others see the gym name.

## Decisions

| Decision | Why |
|---|---|
| Native SwiftUI, iOS first | Best camera control (multi-cam capture) and push support |
| Supabase | Postgres with RLS gives privacy guarantees in one place; Auth, Storage, Realtime, and Edge Functions included |
| Photos instead of video | Smaller uploads on gym Wi-Fi; a clear "I was here" moment at start and finish |
| Weights stored in kg | One unit on the server; the app converts for display |
| Sessions bucketed by their start-time zone | Travel doesn't move past workouts to other days |
| PGlite test runner | Database tests run anywhere with Node, no Docker required |
