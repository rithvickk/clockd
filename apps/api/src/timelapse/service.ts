import fs from 'node:fs/promises';
import path from 'node:path';
import type { Db } from '../db.ts';
import type { Renderer } from './render.ts';

/** Where a session's files live on disk. */
export class Storage {
  readonly root: string;

  constructor(dataDir: string) {
    this.root = path.join(dataDir, 'sessions');
  }

  sessionDir(sessionId: string) {
    return path.join(this.root, sessionId);
  }
  framePath(sessionId: string, frameId: string) {
    return path.join(this.sessionDir(sessionId), 'frames', `${frameId}.jpg`);
  }
  videoPath(sessionId: string) {
    return path.join(this.sessionDir(sessionId), 'timelapse.mp4');
  }
  async removeSession(sessionId: string) {
    await fs.rm(this.sessionDir(sessionId), { recursive: true, force: true });
  }
}

/** Picks a frame rate that makes the video roughly 10–30 seconds long. */
export function defaultFps(frameCount: number): number {
  return Math.min(30, Math.max(8, Math.ceil(frameCount / 20)));
}

export class TimelapseService {
  private readonly db: Db;
  private readonly storage: Storage;
  private readonly renderer: Renderer;
  private readonly log: (msg: string, err?: unknown) => void;
  private readonly jobs = new Map<string, Promise<void>>();

  constructor(db: Db, storage: Storage, renderer: Renderer, log: (msg: string, err?: unknown) => void) {
    this.db = db;
    this.storage = storage;
    this.renderer = renderer;
    this.log = log;
  }

  /** A render that was running when the server stopped will never finish: mark it failed. */
  recoverInterrupted() {
    this.db
      .prepare(
        `UPDATE sessions SET timelapse_status = 'failed', timelapse_error = 'Render interrupted by a server restart'
         WHERE timelapse_status = 'rendering'`,
      )
      .run();
  }

  /** Marks the session as rendering and renders in the background. */
  start(sessionId: string, fps: number) {
    this.db
      .prepare(
        `UPDATE sessions SET timelapse_status = 'rendering', timelapse_error = NULL,
           timelapse_fps = ?, timelapse_bytes = NULL WHERE id = ?`,
      )
      .run(fps, sessionId);

    const job = this.render(sessionId, fps).finally(() => this.jobs.delete(sessionId));
    this.jobs.set(sessionId, job);
  }

  isRendering(sessionId: string) {
    return this.jobs.has(sessionId);
  }

  /** Resolves once every queued render has finished (tests and shutdown). */
  async idle() {
    while (this.jobs.size) await Promise.allSettled([...this.jobs.values()]);
  }

  private async render(sessionId: string, fps: number) {
    try {
      const frames = this.db
        .prepare('SELECT id FROM frames WHERE session_id = ? ORDER BY captured_at, id')
        .all(sessionId) as { id: string }[];
      const outPath = this.storage.videoPath(sessionId);
      await this.renderer({
        framePaths: frames.map((f) => this.storage.framePath(sessionId, f.id)),
        fps,
        outPath,
      });
      const { size } = await fs.stat(outPath);
      this.db
        .prepare(`UPDATE sessions SET timelapse_status = 'ready', timelapse_bytes = ? WHERE id = ?`)
        .run(size, sessionId);
    } catch (err) {
      this.log(`timelapse render failed for session ${sessionId}`, err);
      // The session may have been deleted mid-render; this update is then a no-op.
      this.db
        .prepare(`UPDATE sessions SET timelapse_status = 'failed', timelapse_error = ? WHERE id = ?`)
        .run(err instanceof Error ? err.message : String(err), sessionId);
    }
  }
}
