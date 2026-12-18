/**
 * Session timing. The server clock is the source of truth: the phone may be
 * killed, backgrounded or change its clock mid-workout, but the session row
 * always knows when it started and how long it has been paused.
 *
 *   activeMs = (endedAt ?? now) - startedAt - pausedMs - (open pause, if any)
 */

export type SessionStatus = 'active' | 'paused' | 'completed' | 'cancelled';
export type TimelapseStatus = 'none' | 'rendering' | 'ready' | 'failed';

export interface SessionRow {
  id: string;
  user_id: string;
  status: SessionStatus;
  started_at: number;
  ended_at: number | null;
  paused_at: number | null;
  paused_ms: number;
  gym_name: string | null;
  note: string | null;
  goal_ms: number | null;
  frame_interval_s: number;
  timelapse_status: TimelapseStatus;
  timelapse_error: string | null;
  timelapse_fps: number | null;
  timelapse_bytes: number | null;
  created_at: number;
}

export function activeMs(s: SessionRow, now: number): number {
  const end = s.ended_at ?? now;
  const openPause = s.paused_at != null ? end - s.paused_at : 0;
  return Math.max(0, end - s.started_at - s.paused_ms - openPause);
}

export function totalPausedMs(s: SessionRow, now: number): number {
  const end = s.ended_at ?? now;
  return s.paused_ms + (s.paused_at != null ? end - s.paused_at : 0);
}

/** API shape of a session, with times as ISO strings and computed durations. */
export function toSessionJson(s: SessionRow, now: number, frameCount: number) {
  const iso = (ms: number | null) => (ms == null ? null : new Date(ms).toISOString());
  const active = activeMs(s, now);
  return {
    id: s.id,
    status: s.status,
    startedAt: iso(s.started_at),
    endedAt: iso(s.ended_at),
    pausedAt: iso(s.paused_at),
    activeMs: active,
    pausedMs: totalPausedMs(s, now),
    goalMs: s.goal_ms,
    goalReached: s.goal_ms != null ? active >= s.goal_ms : null,
    gymName: s.gym_name,
    note: s.note,
    frameIntervalSeconds: s.frame_interval_s,
    serverTime: iso(now),
    timelapse: {
      status: s.timelapse_status,
      frameCount,
      fps: s.timelapse_fps,
      bytes: s.timelapse_bytes,
      error: s.timelapse_error,
      url: s.timelapse_status === 'ready' ? `/v1/sessions/${s.id}/timelapse.mp4` : null,
    },
  };
}

export type SessionJson = ReturnType<typeof toSessionJson>;
