# Clockd database schema

Postgres on Supabase. Source of truth: [`supabase/migrations/`](../supabase/migrations/).
Tests: [`supabase/tests/database/`](../supabase/tests/database/).

## Tables

```mermaid
erDiagram
  auth_users ||--|| profiles : "sign-up creates"
  profiles ||--|| user_preferences : ""
  profiles ||--|| notification_settings : ""
  profiles ||--o{ device_tokens : ""

  profiles ||--o{ sessions : owns
  sessions ||--o{ session_pauses : ""
  sessions ||--o{ session_locations : "start / end"
  sessions ||--o{ session_exercises : ""
  session_exercises ||--o{ sets : ""
  exercises ||--o{ session_exercises : ""
  sets ||--o{ personal_records : "may set"
  sessions ||--o{ session_tags : ""
  tags ||--o{ session_tags : ""
  sessions ||--o{ session_crews : "shared to"
  crews ||--o{ session_crews : ""

  profiles ||--o{ friendships : "requester / addressee"
  profiles ||--o{ blocks : "blocker / blocked"
  crews ||--o{ crew_members : ""
  profiles ||--o{ crew_members : ""

  sessions ||--o{ kudos : ""
  sessions ||--o{ comments : ""
  profiles ||--o{ messages : "sender / recipient"
  profiles ||--o{ nudges : "sender / recipient"
```

### People

| Table | What it holds | Who can read | Who can write |
|---|---|---|---|
| `profiles` | username (unique, lowercase), display name, avatar path, home gym | every signed-in user, except across a block | the user (not `id`) |
| `user_preferences` | time zone, kg/lb, default privacy, weekly goal (sessions/week), streak minimum minutes, rest-timer default, app blocking during workouts (on/off) and whether unlocking anyway is allowed, when the user accepted the terms (`terms_accepted_at`, set only by `accept_terms()`) | the user | the user |
| `notification_settings` | one on/off flag per push type | the user | the user |
| `device_tokens` | APNs tokens (sandbox/production) | the user | via `register_device_token()`; the user can delete |

Signing up creates all three user rows (trigger on `auth.users`).

### Workouts

| Table | What it holds |
|---|---|
| `sessions` | mode (stopwatch/countdown/interval + its settings), status (in_progress/paused/completed), start, end, **active_seconds** (from the phone), **total_seconds** (computed), end reason (user / pause_timeout / countdown or intervals complete), privacy, title, gym name, notes, time zone at start, **app blocking** (whether apps were blocked, how many times the user unlocked anyway; visible to viewers), **start and end check-in photos** (back camera required, front selfie optional, plus when each was taken), `client_updated_at` for sync |
| `session_pauses` | each pause: start, end, reason (manual / app backgrounded) |
| `session_locations` | latitude, longitude, accuracy at **start** and **end**. Owner-only: viewers only ever see `gym_name` |
| `tags`, `session_tags` | the user's own labels ("Push day") on sessions |
| `session_crews` | which crews a `crew`-privacy session is shared with |
| `exercises` | ~110 built-in exercises (`owner_id` null) with primary + secondary muscle groups and equipment; plus each user's custom exercises |
| `session_exercises` | an exercise done in a session, in order |
| `sets` | reps, **weight_kg**, RPE, warm-up flag, optional duration/distance |
| `personal_records` | heaviest weight for a rep count, and Epley estimated 1RM; written by the server only (phase 3) |

**Photo rules** (enforced by the database): a session must have a start photo;
a completed session must have an end photo, unless the server ended it (after a
long pause, `pause_timeout`, or when abandoned, `abandoned`); photo paths must be
inside that session's own storage folder, and Storage accepts only the four
check-in file names.

**Timing rules**: once completed, a session's start, end, active time, end reason,
time zone, and mode settings are final (later updates to them are ignored, without
an error). Start and end can't be more than an hour in the future.

Ids are UUIDs the phone generates, so a session recorded offline is inserted
with the same id when it syncs, and a retried insert is a no-op. `sets` and `session_exercises` copy `user_id`/`session_id`/`exercise_id`
from their parent with triggers, so they can't be forged and stats can filter
without joins. Only the owner can edit or delete them; a set can't move to another
session exercise, and a session exercise can't move to another session.

### Social

| Table | What it holds | Rules |
|---|---|---|
| `friendships` | one row per pair; pending → accepted | requester is always the caller; only the addressee accepts; either side deletes (decline, cancel, unfriend) |
| `blocks` | blocker → blocked | only the blocker sees it; ends any friendship; blocks requests, messages, and visibility both ways |
| `crews`, `crew_members` | crews with an 8-char invite code; owner + members | only members see a crew; join with `join_crew(code)`; members leave, the owner removes members |
| `kudos`, `comments` | on sessions | only on sessions you can see; no kudos on your own; content from blocked users is hidden |
| `messages` | 1-on-1, friends only | only the two people read it; the recipient marks it read |
| `nudges` | sender → recipient, per day | friends only; unique per sender, recipient, and the sender's local date |
| `reports` | reporter → a user, session, comment, or message, with a reason | only content the reporter can see; the server fills in who's reported; one report per reporter and target; only the reporter reads it; moderators review in the dashboard |

### Account deletion

The `delete-account` Edge Function (`supabase/functions/delete-account/`) lists the
user's files with `account_storage_objects()`, removes them through the Storage
API, then deletes the auth user. Every table cascades from there, including crews
the user owned. `01100-account-deletion.test.sql` checks that nothing is left.

## Privacy rule

Every read of a session, and of anything attached to it (exercises, sets, PRs,
tags, kudos, comments, the check-in photos), goes through one
function, `private.can_view_session`:

- **Owner**: always.
- **Blocked** in either direction: never.
- **private**: owner only.
- **friends**: accepted friends.
- **crew**: members of the crews the session was shared with, while the owner is still in that crew too.

Pauses and exact locations are owner-only for every session. Helper functions live in the `private`
schema, which the Data API doesn't expose, so clients can't call them to probe
who's friends with whom.

## Storage

| Bucket | Path | Access |
|---|---|---|
| `session-photos` (private, 10 MB, jpeg/heic) | `{user_id}/{session_id}/{start\|end}-{back\|front}.jpg` | upload: owner, for a session they own. Read: whoever can see the session |
| `avatars` (public read, 5 MB) | `{user_id}/avatar.jpg` (only that name) | upload: owner |

## Scheduled jobs (pg_cron)

| Job | Schedule | What it does |
|---|---|---|
| `end-abandoned-sessions` | every 15 minutes | `private.end_abandoned_sessions()`: completes sessions still running or paused 12 hours after they started with no update for 12 hours (dead phone, deleted app). `ended_at` = the last update, `end_reason = 'abandoned'`, active time capped, open pauses closed. Otherwise such a session would block the user from starting another |
| `auto-end-paused-sessions` | every minute | `private.auto_end_paused_sessions()`: completes every session whose open pause started more than 20 minutes ago. `ended_at` = the pause start, `end_reason = 'pause_timeout'` (no end photo needed), `active_seconds` capped at the time before the pause, and the open pause closed at the same moment. Sessions marked paused with no open pause row on the server are left for the phone |

## Indexes for the hot paths

| Query | Index |
|---|---|
| A user's history and stats by date | `sessions (user_id, started_at desc)` |
| Feed of shared, finished sessions | `sessions (user_id, ended_at desc, id) where completed and not private` |
| Crew feed / leaderboard | `session_crews (crew_id, session_id)`, `crew_members (user_id)` |
| Exercise progress and PR lookups | `sets (user_id, exercise_id, completed_at)`, `personal_records (user_id, exercise_id, kind, reps, achieved_at desc)` |
| Conversation thread | `messages (pair_low, pair_high, created_at desc)` |
| Unread count | `messages (recipient_id, created_at) where read_at is null` |
| Friend lookups | unique `friendships (least(a,b), greatest(a,b))` |
| One running session per user | unique `sessions (user_id) where in_progress or paused` |
| Auto-end job | `sessions (id) where paused`, `session_pauses (session_id, started_at desc) where ended_at is null` |

Every foreign key also has an index, so deleting an account (which cascades
from `profiles`) or a custom exercise never scans a whole table.

## Conventions

`supabase/tests/database/00900-conventions.test.sql` checks the catalog, so a new
migration that breaks one of these fails the tests:

- every foreign key has an index;
- every function sets `search_path`;
- no function in `public` or `private` is executable by `anon` (Postgres grants
  execute to `PUBLIC` by default: each new function needs
  `revoke all on function ... from public, anon`, then grants `authenticated`);
- policies call `(select auth.uid())`, not `auth.uid()` per row;
- every table with `updated_at` has the `set_updated_at` trigger;
- nothing in `public` is granted to `PUBLIC`.

`00100-rls-coverage` adds: RLS on every table, a select policy on every table,
and no table or column grants to `anon`.

## Coming in later phases

- Phase 3: stats views/functions, streak calculation, PR detection trigger.
- Phase 5: feed and leaderboard functions, Realtime presence and message channels.
- Phase 6: notification Edge Function and the triggers that call it.
