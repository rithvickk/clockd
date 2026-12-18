# Latent Gym API

Tracks gym sessions (time trained, pauses, goals, streaks) and builds a
timelapse video of each workout from frames the phone uploads.

Stack: Node 24+ running TypeScript natively, Fastify, the built-in
`node:sqlite`, and ffmpeg (bundled through `ffmpeg-static`) for the video.

```bash
cd apps/api
npm install
npm run dev        # http://localhost:3000, data in ./data
npm test
npm run typecheck
```

Config by env var (see `.env.example`): `PORT`, `HOST`, `DATA_DIR`, `DB_FILE`,
`FFMPEG_PATH`, `MAX_FRAME_BYTES`, `MAX_FRAMES_PER_SESSION`.

## How it works

**Time.** The server clock is the source of truth, so the timer survives the
app being killed or the phone's clock changing. A session stores `startedAt`,
`endedAt`, the total paused time and any open pause;
`activeMs = end - start - paused`. The app shows a live timer from
`startedAt`/`pausedMs` and calls `GET /v1/sessions/active` on launch to restore it.

**Timelapse.** While a session runs, the app takes a photo every
`frameIntervalSeconds` (default 5) and uploads it as a JPEG with the time it was
taken. Frames can arrive late and out of order (offline queue); they're sorted
by `capturedAt`. Ending the session renders them into an MP4 in the
background: poll the session until `timelapse.status` is `ready`, then play
`timelapse.url`. Default speed targets a 10–30 s video; pass `fps` to change it.
Flush queued frames **before** calling `end`; once rendering starts, new frames
are refused.

**Stats.** Days are bucketed in the time zone the app passes (`?tz=`), by the
day a session started. A streak day needs a session of at least 10 minutes;
not having trained yet today doesn't break the streak.

## Endpoints

All `/v1` routes except `POST /v1/users` need `Authorization: Bearer <token>`.
Errors look like `{ "error": { "code": "...", "message": "..." } }`.

| Method | Path | |
|---|---|---|
| POST | `/v1/users` | Create an anonymous account → `{ id, token }`. Store the token in secure storage. |
| GET | `/v1/me` | Current user |
| POST | `/v1/sessions` | Start: `{ gymName?, note?, goalMinutes?, frameIntervalSeconds? }`. 409 `session_already_running` if one is open. |
| GET | `/v1/sessions/active` | `{ session }` or `{ session: null }` |
| GET | `/v1/sessions?limit=&before=` | History, newest first; pass `nextBefore` as `before` for the next page |
| GET | `/v1/sessions/:id` | One session |
| PATCH | `/v1/sessions/:id` | Edit gym name, note, goal, frame interval |
| POST | `/v1/sessions/:id/pause` | |
| POST | `/v1/sessions/:id/resume` | |
| POST | `/v1/sessions/:id/end` | `{ timelapse?: true, fps? }`. Starts the render if there are 2+ frames. |
| POST | `/v1/sessions/:id/cancel` | Abandon: excluded from stats, frames deleted |
| DELETE | `/v1/sessions/:id` | Delete the session and its files |
| POST | `/v1/sessions/:id/frames?capturedAt=ISO` | Upload a JPEG frame: raw `image/jpeg` body or multipart field `file` (max 2 MB) |
| GET | `/v1/sessions/:id/frames` | Frame list with image URLs |
| GET | `/v1/sessions/:id/frames/:frameId.jpg` | Frame image |
| POST | `/v1/sessions/:id/timelapse` | `{ fps? }`. Re-render (after a failure, or at another speed) → 202 |
| GET | `/v1/sessions/:id/timelapse.mp4` | The video, with Range support |
| GET | `/v1/stats?tz=America/New_York&days=7` | Today, totals, average/longest session, current/longest streak, per-day totals |
| GET | `/health` | |

A session in responses:

```json
{
  "id": "…", "status": "active | paused | completed | cancelled",
  "startedAt": "…", "endedAt": null, "pausedAt": null,
  "activeMs": 1200000, "pausedMs": 0, "goalMs": 3600000, "goalReached": false,
  "gymName": "Iron Temple", "note": null, "frameIntervalSeconds": 5,
  "serverTime": "…",
  "timelapse": { "status": "none | rendering | ready | failed", "frameCount": 240,
                 "fps": 12, "bytes": null, "error": null, "url": null }
}
```

`serverTime` lets the app correct for its own clock drift when it runs the live timer.

## Layout

```
src/
  server.ts            entry point
  app.ts               builds the Fastify app (used by tests too)
  config.ts, db.ts     env config; SQLite schema + migrations
  auth.ts              device tokens
  sessions.ts          timing math + response shape
  stats.ts             daily totals and streaks
  timelapse/           ffmpeg renderer, background render jobs, file layout
  routes/              HTTP handlers
test/api.test.ts       end-to-end tests (fake clock, fake + real renderer)
```

## Not done yet

- Files are on local disk. For production, move frames/videos to object
  storage (S3/R2) and render in a worker instead of the API process.
- Real sign-in (Apple/Google) attached to the anonymous user.
- No rate limiting yet.
