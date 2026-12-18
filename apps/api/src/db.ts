import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs';
import path from 'node:path';

export type Db = DatabaseSync;

/** Each entry runs once, in order; the index is stored in PRAGMA user_version. */
const migrations: string[] = [
  `
  CREATE TABLE users (
    id          TEXT PRIMARY KEY,
    token_hash  TEXT NOT NULL UNIQUE,
    created_at  INTEGER NOT NULL
  );

  CREATE TABLE sessions (
    id                 TEXT PRIMARY KEY,
    user_id            TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    status             TEXT NOT NULL CHECK (status IN ('active','paused','completed','cancelled')),
    started_at         INTEGER NOT NULL,
    ended_at           INTEGER,
    paused_at          INTEGER,
    paused_ms          INTEGER NOT NULL DEFAULT 0,
    gym_name           TEXT,
    note               TEXT,
    goal_ms            INTEGER,
    frame_interval_s   INTEGER NOT NULL DEFAULT 5,
    timelapse_status   TEXT NOT NULL DEFAULT 'none'
                       CHECK (timelapse_status IN ('none','rendering','ready','failed')),
    timelapse_error    TEXT,
    timelapse_fps      INTEGER,
    timelapse_bytes    INTEGER,
    created_at         INTEGER NOT NULL
  );
  CREATE INDEX sessions_user_started ON sessions(user_id, started_at DESC);
  -- At most one running session per user.
  CREATE UNIQUE INDEX sessions_one_open ON sessions(user_id) WHERE status IN ('active','paused');

  CREATE TABLE frames (
    id           TEXT PRIMARY KEY,
    session_id   TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
    captured_at  INTEGER NOT NULL,
    bytes        INTEGER NOT NULL,
    created_at   INTEGER NOT NULL
  );
  CREATE INDEX frames_session_captured ON frames(session_id, captured_at, id);
  `,
];

export function openDb(file: string): Db {
  if (file !== ':memory:') fs.mkdirSync(path.dirname(file), { recursive: true });
  const db = new DatabaseSync(file);
  db.exec('PRAGMA journal_mode = WAL; PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 5000;');
  migrate(db);
  return db;
}

function migrate(db: Db) {
  const { user_version } = db.prepare('PRAGMA user_version').get() as { user_version: number };
  for (let v = user_version; v < migrations.length; v++) {
    db.exec('BEGIN');
    try {
      db.exec(migrations[v]!);
      db.exec(`PRAGMA user_version = ${v + 1}`);
      db.exec('COMMIT');
    } catch (err) {
      db.exec('ROLLBACK');
      throw err;
    }
  }
}
