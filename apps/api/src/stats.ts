import { activeMs, type SessionRow } from './sessions.ts';

/** A session counts toward streaks only if it lasted at least this long. */
export const MIN_STREAK_SESSION_MS = 10 * 60 * 1000;

export function isValidTimeZone(tz: string): boolean {
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

/** YYYY-MM-DD of an instant, in the user's time zone. */
export function dayKey(ms: number, tz: string): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: tz,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date(ms));
}

/** Calendar arithmetic on YYYY-MM-DD keys (time-zone independent). */
export function addDays(key: string, days: number): string {
  const d = new Date(`${key}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

interface DayTotal {
  date: string;
  activeMs: number;
  sessions: number;
}

/**
 * Stats over completed sessions plus the running one (if any). A session is
 * attributed to the day it started, in `tz`.
 */
export function computeStats(rows: SessionRow[], now: number, tz: string, days = 7) {
  const byDay = new Map<string, DayTotal>();
  const streakDays = new Set<string>();
  let totalActiveMs = 0;
  let completed = 0;
  let longestSessionMs = 0;

  for (const s of rows) {
    if (s.status === 'cancelled') continue;
    const ms = activeMs(s, now);
    const key = dayKey(s.started_at, tz);
    const day = byDay.get(key) ?? { date: key, activeMs: 0, sessions: 0 };
    day.activeMs += ms;
    day.sessions += 1;
    byDay.set(key, day);
    totalActiveMs += ms;
    if (s.status === 'completed') {
      completed += 1;
      longestSessionMs = Math.max(longestSessionMs, ms);
    }
    if (ms >= MIN_STREAK_SESSION_MS) streakDays.add(key);
  }

  const today = dayKey(now, tz);
  const recentDays: DayTotal[] = [];
  for (let i = days - 1; i >= 0; i--) {
    const key = addDays(today, -i);
    recentDays.push(byDay.get(key) ?? { date: key, activeMs: 0, sessions: 0 });
  }

  // Current streak: today counts if trained, but not training yet today doesn't break it.
  let currentStreakDays = 0;
  let cursor = streakDays.has(today) ? today : addDays(today, -1);
  while (streakDays.has(cursor)) {
    currentStreakDays++;
    cursor = addDays(cursor, -1);
  }

  let longestStreakDays = 0;
  for (const key of streakDays) {
    if (streakDays.has(addDays(key, -1))) continue; // not the start of a run
    let len = 1;
    while (streakDays.has(addDays(key, len))) len++;
    longestStreakDays = Math.max(longestStreakDays, len);
  }

  const completedMs = rows
    .filter((s) => s.status === 'completed')
    .reduce((sum, s) => sum + activeMs(s, now), 0);

  return {
    timeZone: tz,
    today: byDay.get(today) ?? { date: today, activeMs: 0, sessions: 0 },
    totalActiveMs,
    completedSessions: completed,
    averageSessionMs: completed ? Math.round(completedMs / completed) : 0,
    longestSessionMs,
    currentStreakDays,
    longestStreakDays,
    recentDays,
  };
}
