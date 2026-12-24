# Prompt for the Clockd iOS frontend

Paste everything below the line into your AI coding assistant (or read it
yourself). It describes the backend exactly as it exists in this repo, so the
app and the database agree on names, types, and rules. If something here
doesn't match `supabase/migrations/`, the migrations win; tell the backend side.

---

You are building the iOS app for **Clockd**, a gym accountability app: users
take a photo when they start and when they finish a workout, log what they
lifted, keep a weekly streak, and stay accountable with friends and crews.
The backend (Supabase) is already built and tested. Build the app against it
exactly as described here. Don't invent columns, tables, or endpoints; if you
need one, stop and say what's missing.

All names, copy, and visual design must be original. Don't copy any other
app's name, branding, logo, or text.

## Stack

- Swift, SwiftUI, iOS 17+, Swift Concurrency (async/await), Observation (`@Observable`).
- Supabase via the official `supabase-swift` package (Swift Package Manager:
  `https://github.com/supabase/supabase-swift`). Use its Auth, PostgREST,
  Storage, and (later) Realtime clients.
- AVFoundation for the camera (`AVCaptureMultiCamSession` for simultaneous back +
  front capture where `AVCaptureMultiCamSession.isMultiCamSupported`; otherwise back camera only).
- Core Location for check-in location (When In Use authorization only).
- Local persistence for the offline queue: SwiftData (or files in Application Support).

Project lives in `ios/` (`ios/Clockd.xcodeproj`, app target `Clockd`).

### Secrets and config

- Put `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` (the anon/publishable key) in
  `ios/Config/Secrets.xcconfig`, which is git-ignored. Commit
  `ios/Config/Secrets.example.xcconfig` with placeholder values. Expose them to
  the app through Info.plist build-setting substitution and read them at launch.
  (In xcconfig, write URLs as `https:/$()/xyz.supabase.co` because `//` starts a comment.)
- Never put the service-role key in the app.
- Info.plist: `NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`,
  `NSPhotoLibraryAddUsageDescription` (saving/sharing check-ins), and a URL type
  with scheme `clockd` for magic links.
- Capabilities: Sign in with Apple, Push Notifications, Background Modes →
  Remote notifications.

## Auth

- **Sign in with Apple** (native): use `ASAuthorizationAppleIDProvider` with a
  SHA-256 hashed nonce, then
  `supabase.auth.signInWithIdToken(credentials: .init(provider: .apple, idToken: ..., nonce: rawNonce))`.
  Apple only returns the user's name on the very first sign-in: if present,
  write it to `profiles.display_name` right after sign-in.
- **Email magic link**: `supabase.auth.signInWithOTP(email:, redirectTo: URL(string: "clockd://auth-callback")!, data: ["timezone": .string(TimeZone.current.identifier)])`.
  Handle the link in `.onOpenURL { try await supabase.auth.session(from: url) }`.
- Signing up automatically creates the user's rows in `profiles`,
  `user_preferences`, and `notification_settings`. Never insert into these
  tables; only update them.
- **Onboarding** (required before using the app): if `profiles.username` is
  null, ask for one. Rule: `^[a-z0-9_.]{3,20}$` (lowercase it before saving).
  A taken username fails with Postgres error `23505`.
- On every launch, if `user_preferences.timezone` != `TimeZone.current.identifier`,
  update it.

## Data contract

Times are `timestamptz` (ISO 8601 with offset; supabase-swift handles `Date`).
IDs are UUIDs. **The app generates the UUIDs** for rows it creates (sessions,
pauses, session exercises, sets, tags, comments, messages) so offline retries
are idempotent. Map snake_case columns with explicit `CodingKeys`.

**Never send** `user_id`, `owner_id`, `requester_id`, `sender_id`, `created_at`,
`updated_at`, or `total_seconds`. The database fills them in from the signed-in
user, and sending them fails with a permission error (`42501`).

### Enums (exact raw values)

| Enum | Values |
|---|---|
| `privacy_level` | `private`, `friends`, `crew` |
| `session_mode` | `stopwatch`, `countdown`, `interval` |
| `session_status` | `in_progress`, `paused`, `completed` |
| `session_end_reason` | `user`, `pause_timeout`, `countdown_complete`, `intervals_complete`, `abandoned` (server only) |
| `pause_reason` | `manual`, `backgrounded` |
| `checkin_moment` | `start`, `end` |
| `weight_unit` | `kg`, `lb` |
| `muscle_group` | `chest`, `back`, `shoulders`, `biceps`, `triceps`, `forearms`, `core`, `quads`, `hamstrings`, `glutes`, `calves`, `full_body`, `cardio` |
| `equipment_type` | `barbell`, `dumbbell`, `machine`, `cable`, `bodyweight`, `kettlebell`, `band`, `other` |
| `pr_kind` | `heaviest_for_reps`, `estimated_1rm` |
| `friendship_status` | `pending`, `accepted` |
| `crew_role` | `owner`, `member` |
| `apns_environment` | `sandbox`, `production` |
| `report_reason` | `spam`, `harassment`, `hate`, `nudity`, `violence`, `self_harm`, `impersonation`, `other` |
| `report_status` | `open`, `actioned`, `dismissed` (read-only for the app) |

### Tables the app writes

**`profiles`** (read: everyone signed in; update own): `id`, `username`,
`display_name` (1–50), `avatar_path` (path in the `avatars` bucket), `home_gym` (≤100).

**`user_preferences`** (own only; update only): `timezone`, `weight_unit`,
`default_privacy`, `weekly_goal_sessions` (1–7, default 3),
`streak_min_active_minutes` (5–240, default 30), `rest_timer_default_seconds` (10–900, default 90),
`block_apps_during_workouts` (boolean, default `false`), `allow_unlock_anyway` (boolean, default `true`).
Which apps to block is a Screen Time selection that stays on the device; it is not stored on the server.

**`notification_settings`** (own only; update only): booleans `friend_requests`,
`kudos`, `comments`, `messages`, `nudges`, `friend_started_workout`, `streak_reminder`.

**`sessions`**, writable columns:

| Column | Notes |
|---|---|
| `id` | app-generated UUID |
| `mode` | default `stopwatch` |
| `status` | `in_progress` → `paused` ↔ `in_progress` → `completed`. A completed session can't be reopened |
| `started_at`, `ended_at` | `ended_at` set if and only if `status = completed` |
| `active_seconds` | training time excluding pauses, computed on the phone (see Timer) |
| `timezone` | `TimeZone.current.identifier` at start (defaults from preferences if omitted) |
| `countdown_seconds` | required for `countdown` (60–86400) |
| `interval_work_seconds`, `interval_rest_seconds`, `interval_rounds` | all required for `interval` |
| `end_reason` | set if and only if `status = completed` |
| `privacy` | omit to use the user's default |
| `title` (≤100), `gym_name` (≤100), `notes` (≤5000) | optional. `gym_name` is the only location info other users see |
| `start_photo_path`, `start_photo_front_path`, `start_photo_taken_at` | **start photo required** on insert (front is optional) |
| `end_photo_path`, `end_photo_front_path`, `end_photo_taken_at` | **required when completing**, unless the server ended it (`pause_timeout`, `abandoned`) |

Once a session is `completed`, its timing is final: updates to `started_at`,
`ended_at`, `active_seconds`, `end_reason`, `timezone`, and the mode settings are
ignored (no error; the server keeps its values, so re-fetch the row after
syncing). Title, notes, privacy, gym name, and photos stay editable. `started_at`
and `ended_at` more than an hour in the future fail with `23514`.
| `apps_blocked` | boolean, default `false`. Set `true` when apps were blocked during this session |
| `unlock_count` | integer ≥ 0, default 0. How many times the user unlocked the blocked apps anyway. Send the device's running total, not an increment |
| `client_updated_at` | when the user last changed it on the device |

Read-only: `user_id`, `total_seconds` (computed), `created_at`, `updated_at`.
Everyone who can see a session (see Privacy) sees all of these columns, including
`apps_blocked` and `unlock_count`.
Only one session per user can be `in_progress`/`paused` at a time (`23505` otherwise).
`active_seconds` can't exceed wall-clock time plus 60 seconds (`23514`).

**`session_pauses`**: `id`, `session_id`, `started_at`, `ended_at` (null while
paused), `reason`. Update only `ended_at`. Visible to the owner only.

**`session_locations`** (owner-only, never shown to others): `session_id`,
`moment` (`start`/`end`), `latitude`, `longitude`, `accuracy_m`, `recorded_at`.
Primary key is (`session_id`, `moment`).

**`exercises`**: read gives the ~110 built-in exercises (`owner_id` null), the
user's custom ones, **and friends' custom exercises that appear in sessions the
user can see**. For the exercise picker, filter to
`owner_id.is.null,owner_id.eq.<my user id>` (PostgREST `or`); logging someone
else's custom exercise fails with `42501`. Create custom: `id`, `name` (unique per user, case-insensitive),
`primary_muscle`, `secondary_muscles` (array), `equipment`, `is_bodyweight`.

**`session_exercises`**: `id`, `session_id`, `exercise_id`, `position`, `notes`.

**`sets`**: `id`, `session_exercise_id`, `position`, `reps` (0–1000),
`weight_kg` (0–1500, 2 decimals), `rpe` (1–10), `duration_seconds`,
`distance_m`, `is_warmup`, `completed_at`. The server copies `session_id`,
`user_id`, and `exercise_id` from the parent.

**Editing and deleting logged work** (owner only, also after the session is completed):

- `session_exercises`: update `exercise_id`, `position`, `notes`. Changing
  `exercise_id` moves its sets to the new exercise. `session_id` can't change (`42501`).
- `sets`: update `position`, `reps`, `weight_kg`, `rpe`, `duration_seconds`,
  `distance_m`, `is_warmup`, `completed_at`. `session_exercise_id` can't change
  (`42501`): to move a set, delete it and insert a new one.
- Delete either by `id`. Deleting a session exercise deletes its sets; deleting a
  set deletes any personal record it set. Deleting a row that's already gone
  succeeds with no rows affected, so a retried delete is harmless.
- Anyone else's update or delete affects zero rows (no error), even for friends
  who can see the session.

**Weights are always stored in kg.** Convert with `1 lb = 0.45359237 kg`, round
to 2 decimals for storage, and display in `user_preferences.weight_unit`.
Round the displayed value sensibly (e.g. 225 lb must round-trip as 225 lb).

**`tags`**: `id`, `name` (1–30, unique per user), `color` (`#RRGGBB`).
**`session_tags`**: (`session_id`, `tag_id`); only your own tags on your own sessions.
**`session_crews`**: (`session_id`, `crew_id`); which crews a `crew`-privacy session is shared with.

**`personal_records`**: read-only. The server will write them (phase 3). Columns:
`id`, `user_id`, `exercise_id`, `session_id`, `set_id`, `kind`, `reps` (null for
`estimated_1rm`), `value_kg`, `previous_value_kg`, `achieved_at`.

Nullable columns must be optionals in Swift models, or decoding fails. In particular
`tags.color`, `sessions.client_updated_at`, and every column described as optional.

### Storage

Bucket **`session-photos`** (private, JPEG or HEIC, ≤10 MB). Paths, exactly:

```
{user_id}/{session_id}/start-back.jpg
{user_id}/{session_id}/start-front.jpg     (only when dual capture is available)
{user_id}/{session_id}/end-back.jpg
{user_id}/{session_id}/end-front.jpg
```

`user_id` and `session_id` are lowercase UUID strings. The database rejects
photo paths outside the session's own folder, and Storage accepts only these four
file names (anything else is a 403). Upload with `upsert: true`. The
session row must exist on the server before its photos upload (the storage
policy checks you own the session). Display photos with signed URLs
(`createSignedURL(path:expiresIn:)`, or `createSignedURLs` for lists); never
assume public URLs. Compress to roughly 1600 px on the long edge, JPEG quality ~0.8.

Deleting a session doesn't delete its photos: the database can't remove storage
files. After the session delete succeeds, remove the photo paths it had from
`session-photos` (`remove(paths:)`); queue this like any other write. Nobody else
can see the photos once the session row is gone, so a failed cleanup is wasted
space, not a leak.

Bucket **`avatars`** (public read): exactly `{user_id}/avatar.jpg` (other names are refused); store the path in
`profiles.avatar_path`.

### RPC functions

- `join_crew(code text) → uuid` (crew id). A wrong code raises `P0002`.
- `register_device_token(p_token text, p_environment apns_environment, p_app_version text)`:
  token as lowercase hex; `sandbox` for debug builds, `production` for TestFlight/App Store.
- `accept_terms() → timestamptz`: records that the user agreed to the terms
  (server time; calling again keeps the first time). Read the result back from
  `user_preferences.terms_accepted_at`.

### Edge Functions

- **`delete-account`** (POST, no body): `client.functions.invoke("delete-account")`
  with the signed-in session. Deletes the user's photos, avatar, and every row
  they own, then the login itself. `200 {"deleted": true}`; `401` not signed in;
  `500` something failed and the account still exists (safe to retry). Not
  queued: it needs a connection, so show an error when offline.

## The workout flow

1. **Start**: generate the session UUID. Open the camera and take the start
   photo (back, plus front if supported). The user can't start without it.
   Save the image files locally first. Request a one-shot location
   (`CLLocationManager.requestLocation()`). If location is denied, continue
   without it (location is optional; photos are not).
2. Insert the `sessions` row (`status = in_progress`, `started_at`, mode
   settings, photo paths, `start_photo_taken_at`, `timezone`, `gym_name` if known),
   then the `session_locations` start row, then upload the photos.
3. **During**: the timer modes are stopwatch, countdown, and intervals (work/rest
   rounds). There's also a one-tap rest timer between sets, defaulting to
   `rest_timer_default_seconds`; rest time counts as active time. Log exercises
   and sets as they happen.
4. **Pause**: insert a `session_pauses` row (`reason = manual`) and set
   `status = paused`. Resume: set its `ended_at` and `status = in_progress`.
   If the app goes to the background, don't pause; locking the phone must
   not stop the workout.
5. **Auto-end**: if a session has been paused for more than **20 minutes**, end
   it with `ended_at` = the moment the pause started, `end_reason = pause_timeout`,
   and no end photo. Check on resume, on launch, and with a local notification
   at the 20-minute mark. The server does the same every minute for phones that
   never come back: it sets `status = completed`, `ended_at` = the open pause's
   `started_at`, `end_reason = pause_timeout`, caps `active_seconds` at the time
   before the pause, and closes the open pause (`ended_at` = its `started_at`).
   So when the app comes back, a queued resume fails with `22023` (a completed
   session can't be reopened): treat it as permanent, drop that session's queued
   pause/resume items, and re-fetch the session row from the server.
6. **Finish**: take the end photo (required), get the end location, then update
   the session: `status = completed`, `ended_at`, `end_reason`
   (`user`/`countdown_complete`/`intervals_complete`), final `active_seconds`,
   end photo paths and `end_photo_taken_at`; insert the `session_locations` end
   row; upload the photos.
7. **Abandoned**: if a session is still running or paused 12 hours after it
   started and the server hasn't heard about it for 12 hours (dead phone,
   deleted app), the server ends it: `end_reason = abandoned`, `ended_at` = the
   last time it was updated, no end photo. On launch and after sign-in, fetch
   your sessions with `status` in (`in_progress`, `paused`). If one exists that
   this phone doesn't know about, offer to finish it (end photo) or discard it
   (delete), because otherwise inserting a new session fails with `23505`.

### Timer correctness

Don't count with a ticking timer. Store `started_at` and the pause intervals;
compute `active = now - started_at - sum(pauses)` whenever you display or save.
That stays correct across locking, backgrounding, and app restarts. Persist an
in-progress session locally so a crash or force-quit restores it.

### Offline sync (never lose a workout)

- Every write goes into a local, persistent, ordered queue first; the UI reads
  local state. A sync worker drains the queue when online (use `NWPathMonitor`)
  and retries with backoff.
- Order per session: session insert → pauses, locations, session_exercises,
  sets, tags → photo uploads → session updates.
- Creates are **insert with `ignoreDuplicates: true`** (`ON CONFLICT DO NOTHING`),
  so a retried create is harmless. Changes are **updates by `id`** with only the
  changed columns. Don't use merge-upserts: some columns (like ids) aren't
  updatable, so a merge-upsert can fail with `42501`.
- Keep photo files on disk until their upload succeeds.
- Retry **only** network errors, timeouts, HTTP 5xx, and 429. Every Postgres
  error (codes starting `22`, `23`, `42`, `P0`, e.g. `23505`, `23503`, `23514`,
  `22023`, `42501`) and every Storage 4xx is permanent: stop retrying that item,
  keep it locally, and show the user something actionable. Retrying a permanent
  error forever blocks the rest of that session's sync, including its completion.
- Edits and deletes of logged sets and exercises are queued too (update or
  delete by `id`), not just inserts.
- **Sign-out** must clear everything local for that user before anyone else can
  sign in: the active workout, cached history, the sync queue, and pending photo
  files (warn first if unsynced items exist), and delete this device's row from
  `device_tokens`.

## Social (tables exist; the feed/leaderboard functions come in phase 5)

- **Friends**: send = insert `friendships (addressee_id)`. The addressee accepts
  with `update friendships set status = 'accepted'`. Decline, cancel, or unfriend
  = delete the row. One row per pair (`23505` if it already exists in either direction).
- **Block**: insert `blocks (blocked_id)`; unblock = delete. Blocking removes the
  friendship and hides each user from the other.
- **Crews**: create = insert `crews (name)`; the creator becomes owner and a code
  is generated (`invite_code`, 8 characters). Join with `join_crew(code)`.
  Leave = delete your `crew_members` row. The owner removes members the same way
  and can rename the crew or set a new `invite_code` (`^[A-Z2-9]{8}$`).
- **Kudos**: insert `kudos (session_id)`; remove = delete. Not on your own sessions.
- **Comments**: insert `comments (id, session_id, body)` (1–1000 chars). Edit your
  own body. Delete your own, or any comment on your own session.
- **Messages** (friends only): insert `messages (id, recipient_id, body)` (1–2000).
  Thread = rows where the two users are sender/recipient, newest first. The
  recipient marks them read by setting `read_at`.
- **Nudges** (friends only): insert `nudges (recipient_id)`. One per friend per
  day; a second one fails with `23505`, so show "already nudged today".
- **Report** (required by the App Store): insert `reports (id, reason, details?)`
  plus exactly one target: `session_id`, `comment_id`, `message_id`, or, for a
  person, `reported_user_id`. For content, the server fills `reported_user_id`
  itself. You can report what you can see: sessions and comments visible to you,
  messages sent to you, any profile. `42501` = not allowed; `23505` = already
  reported, so show it as success. Offer a Report action on every session card,
  comment, message, and profile, with the reasons from `report_reason` and an
  optional note (≤1000 chars). Afterwards, hide that item for the reporter and
  offer to block the person. The reported user never sees reports.
- **Terms** (required by the App Store before people can post to each other):
  if `user_preferences.terms_accepted_at` is null, show the terms of use (no
  tolerance for objectionable content or abusive users) with an Agree button
  that calls `accept_terms()`. Don't allow the feed, comments, messages, or
  sharing until it's set.
- **Delete account** (required by the App Store): Settings → Delete account →
  a confirmation that says it's permanent and removes workouts, photos, crews
  you own, and messages → call `delete-account` → on `200`, clear everything
  local exactly as sign-out does, and return to the sign-in screen.
- **Privacy**: `private` (only you), `friends`, or `crew` (only the crews you pick,
  via `session_crews`). The database enforces it on every read. Don't filter
  in the app as a substitute.

## Not built yet (don't compute these on the phone)

Stats, streaks, PR detection, the feed query, leaderboards, presence, and push
sending are server-side and arrive in later phases. Build their screens against
a protocol (e.g. `StatsProviding`) with mock data, so the real Supabase calls
can be swapped in. Don't calculate stats, streaks, or PRs locally as the source
of truth.

## Error codes to handle

| Code | Meaning in Clockd |
|---|---|
| `23505` | duplicate: username taken, a session already running, already friends/requested, already nudged today, duplicate tag or exercise name, already reported (treat as success) |
| `23514` | validation: missing start/end photo, bad username format, active time > elapsed, missing mode settings, a time more than an hour in the future, reporting yourself |
| `23503` | still in use: deleting a custom exercise that has been logged. Tell the user it's in their history |
| `22023` | invalid time zone, or trying to reopen a completed session |
| `42501` | not allowed: RLS denied, or you sent a column you can't write |
| `P0002` | invalid crew invite code |

## Done means

- Builds with no warnings on Xcode 16+, runs on a device (the camera doesn't work in the Simulator; use a mock camera there).
- A full session works in airplane mode and syncs later without duplicates.
- No secrets committed; `Secrets.xcconfig` is git-ignored.
