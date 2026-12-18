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
| `user_preferences` | time zone, kg/lb, default privacy, weekly goal (sessions/week), streak minimum minutes, rest-timer default, timelapse frame interval | the user | the user |
| `notification_settings` | one on/off flag per push type | the user | the user |
| `device_tokens` | APNs tokens (sandbox/production) | the user | via `register_device_token()`; the user can delete |

Signing up creates all three user rows (trigger on `auth.users`).

### Workouts

| Table | What it holds |
|---|---|
| `sessions` | mode (stopwatch/countdown/interval + its settings), status (in_progress/paused/completed), start, end, **active_seconds** (from the phone), **total_seconds** (computed), end reason (user / pause_timeout / countdown or intervals complete), privacy, title, gym name, notes, time zone at start, timelapse paths + `edit_settings` JSON, `client_updated_at` for sync |
| `session_pauses` | each pause: start, end, reason (manual / app backgrounded) |
| `tags`, `session_tags` | the user's own labels ("Push day") on sessions |
| `session_crews` | which crews a `crew`-privacy session is shared with |
| `exercises` | ~110 built-in exercises (`owner_id` null) with primary + secondary muscle groups and equipment; plus each user's custom exercises |
| `session_exercises` | an exercise done in a session, in order |
| `sets` | reps, **weight_kg**, RPE, warm-up flag, optional duration/distance |
| `personal_records` | heaviest weight for a rep count, and Epley estimated 1RM; written by the server only (phase 3) |

Ids are UUIDs the phone can generate, so a session recorded offline is upserted
when it syncs. `sets` and `session_exercises` copy `user_id`/`session_id`/`exercise_id`
from their parent with triggers, so they can't be forged and stats can filter
without joins.

### Social

| Table | What it holds | Rules |
|---|---|---|
| `friendships` | one row per pair; pending → accepted | requester is always the caller; only the addressee accepts; either side deletes (decline, cancel, unfriend) |
| `blocks` | blocker → blocked | only the blocker sees it; ends any friendship; blocks requests, messages, and visibility both ways |
| `crews`, `crew_members` | crews with an 8-char invite code; owner + members | only members see a crew; join with `join_crew(code)`; members leave, the owner removes members |
| `kudos`, `comments` | on sessions | only on sessions you can see; no kudos on your own; content from blocked users is hidden |
| `messages` | 1-on-1, friends only | only the two people read it; the recipient marks it read |
| `nudges` | sender → recipient, per day | friends only; unique per sender, recipient, and the sender's local date |

## Privacy rule

Every read of a session, and of anything attached to it (exercises, sets, PRs,
tags, kudos, comments, the timelapse and thumbnail files), goes through one
function, `private.can_view_session`:

- **Owner**: always.
- **Blocked** in either direction: never.
- **private**: owner only.
- **friends**: accepted friends.
- **crew**: members of the crews the session was shared with, while the owner is still in that crew too.

Pauses are owner-only for every session. Helper functions live in the `private`
schema, which the Data API doesn't expose, so clients can't call them to probe
who's friends with whom.

## Storage

| Bucket | Path | Access |
|---|---|---|
| `timelapses` (private, 500 MB, mp4/mov) | `{user_id}/{session_id}/…` | upload: owner, for a session they own. Read: whoever can see the session |
| `thumbnails` (private, 5 MB, jpeg) | `{user_id}/{session_id}/…` | same as timelapses |
| `avatars` (public read, 5 MB) | `{user_id}/…` | upload: owner |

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

## Coming in later phases

- Phase 2: auto-end after 20 minutes paused (`pg_cron` job), sync conflict handling.
- Phase 3: stats views/functions, streak calculation, PR detection trigger.
- Phase 5: feed and leaderboard functions, Realtime presence and message channels.
- Phase 6: notification Edge Function and the triggers that call it.
