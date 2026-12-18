import type { FastifyInstance } from 'fastify';
import { newId, requireUser } from '../auth.ts';
import { badRequest, conflict } from '../errors.ts';
import type { SessionRow } from '../sessions.ts';
import { defaultFps } from '../timelapse/service.ts';
import { frameCount, getOwnedSession, idParams, sessionJson } from './shared.ts';

interface SessionInput {
  gymName?: string | null;
  note?: string | null;
  goalMinutes?: number | null;
  frameIntervalSeconds?: number;
}

const sessionInputSchema = {
  type: 'object',
  additionalProperties: false,
  properties: {
    gymName: { type: ['string', 'null'], maxLength: 120 },
    note: { type: ['string', 'null'], maxLength: 2000 },
    goalMinutes: { type: ['integer', 'null'], minimum: 1, maximum: 600 },
    frameIntervalSeconds: { type: 'integer', minimum: 1, maximum: 120 },
  },
} as const;

const fpsSchema = { type: 'integer', minimum: 1, maximum: 60 } as const;

export async function sessionRoutes(app: FastifyInstance) {
  const { ctx } = app;
  const { db } = ctx;

  const openSession = (userId: string) =>
    db.prepare(`SELECT * FROM sessions WHERE user_id = ? AND status IN ('active','paused')`).get(userId) as
      | SessionRow
      | undefined;

  /** Starts a session. Only one may be running at a time. */
  app.post<{ Body: SessionInput | undefined }>(
    '/v1/sessions',
    { schema: { body: { ...sessionInputSchema, nullable: true } } },
    async (req, reply) => {
      const userId = requireUser(db, req);
      const body = req.body ?? {};
      const running = openSession(userId);
      if (running) throw conflict('session_already_running', `Session ${running.id} is still running; end it first`);

      const id = newId();
      const now = ctx.now();
      db.prepare(
        `INSERT INTO sessions (id, user_id, status, started_at, gym_name, note, goal_ms, frame_interval_s, created_at)
         VALUES (?, ?, 'active', ?, ?, ?, ?, ?, ?)`,
      ).run(
        id,
        userId,
        now,
        body.gymName ?? null,
        body.note ?? null,
        body.goalMinutes != null ? body.goalMinutes * 60_000 : null,
        body.frameIntervalSeconds ?? 5,
        now,
      );
      return reply.status(201).send(sessionJson(ctx, getOwnedSession(ctx, userId, id)));
    },
  );

  /** The running session, if any. The app calls this on launch to restore its timer. */
  app.get('/v1/sessions/active', async (req) => {
    const userId = requireUser(db, req);
    const row = openSession(userId);
    return { session: row ? sessionJson(ctx, row) : null };
  });

  /** History, newest first. Page with `before` = the previous page's `nextBefore`. */
  app.get<{ Querystring: { limit: number; before?: string; includeCancelled: boolean } }>(
    '/v1/sessions',
    {
      schema: {
        querystring: {
          type: 'object',
          properties: {
            limit: { type: 'integer', minimum: 1, maximum: 100, default: 20 },
            before: { type: 'string', format: 'date-time' },
            includeCancelled: { type: 'boolean', default: false },
          },
        },
      },
    },
    async (req) => {
      const userId = requireUser(db, req);
      const { limit, before, includeCancelled } = req.query;
      const rows = db
        .prepare(
          `SELECT * FROM sessions
           WHERE user_id = ? AND started_at < ? ${includeCancelled ? '' : `AND status != 'cancelled'`}
           ORDER BY started_at DESC LIMIT ?`,
        )
        .all(userId, before ? Date.parse(before) : Number.MAX_SAFE_INTEGER, limit) as unknown as SessionRow[];
      const last = rows.at(-1);
      return {
        sessions: rows.map((r) => sessionJson(ctx, r)),
        nextBefore: rows.length === limit && last ? new Date(last.started_at).toISOString() : null,
      };
    },
  );

  app.get<{ Params: { id: string } }>('/v1/sessions/:id', { schema: { params: idParams } }, async (req) => {
    const userId = requireUser(db, req);
    return sessionJson(ctx, getOwnedSession(ctx, userId, req.params.id));
  });

  app.patch<{ Params: { id: string }; Body: SessionInput }>(
    '/v1/sessions/:id',
    { schema: { params: idParams, body: sessionInputSchema } },
    async (req) => {
      const userId = requireUser(db, req);
      const s = getOwnedSession(ctx, userId, req.params.id);
      const b = req.body;
      db.prepare(
        `UPDATE sessions SET gym_name = ?, note = ?, goal_ms = ?, frame_interval_s = ? WHERE id = ?`,
      ).run(
        b.gymName !== undefined ? b.gymName : s.gym_name,
        b.note !== undefined ? b.note : s.note,
        b.goalMinutes !== undefined ? (b.goalMinutes == null ? null : b.goalMinutes * 60_000) : s.goal_ms,
        b.frameIntervalSeconds ?? s.frame_interval_s,
        s.id,
      );
      return sessionJson(ctx, getOwnedSession(ctx, userId, s.id));
    },
  );

  app.post<{ Params: { id: string } }>('/v1/sessions/:id/pause', { schema: { params: idParams } }, async (req) => {
    const userId = requireUser(db, req);
    const s = getOwnedSession(ctx, userId, req.params.id);
    if (s.status !== 'active') throw conflict('invalid_state', `Can't pause a ${s.status} session`);
    db.prepare(`UPDATE sessions SET status = 'paused', paused_at = ? WHERE id = ?`).run(ctx.now(), s.id);
    return sessionJson(ctx, getOwnedSession(ctx, userId, s.id));
  });

  app.post<{ Params: { id: string } }>('/v1/sessions/:id/resume', { schema: { params: idParams } }, async (req) => {
    const userId = requireUser(db, req);
    const s = getOwnedSession(ctx, userId, req.params.id);
    if (s.status !== 'paused') throw conflict('invalid_state', `Can't resume a ${s.status} session`);
    const now = ctx.now();
    db.prepare(
      `UPDATE sessions SET status = 'active', paused_ms = paused_ms + ?, paused_at = NULL WHERE id = ?`,
    ).run(now - s.paused_at!, s.id);
    return sessionJson(ctx, getOwnedSession(ctx, userId, s.id));
  });

  /**
   * Ends the session. Upload any queued frames first: once the timelapse
   * starts rendering, new frames are refused. `timelapse: false` skips the render.
   */
  app.post<{ Params: { id: string }; Body: { timelapse?: boolean; fps?: number } | undefined }>(
    '/v1/sessions/:id/end',
    {
      schema: {
        params: idParams,
        body: {
          type: 'object',
          nullable: true,
          additionalProperties: false,
          properties: { timelapse: { type: 'boolean' }, fps: fpsSchema },
        },
      },
    },
    async (req) => {
      const userId = requireUser(db, req);
      const s = getOwnedSession(ctx, userId, req.params.id);
      if (s.status !== 'active' && s.status !== 'paused') {
        throw conflict('invalid_state', `Session is already ${s.status}`);
      }
      const now = ctx.now();
      const openPause = s.paused_at != null ? now - s.paused_at : 0;
      db.prepare(
        `UPDATE sessions SET status = 'completed', ended_at = ?, paused_ms = paused_ms + ?, paused_at = NULL
         WHERE id = ?`,
      ).run(now, openPause, s.id);

      const frames = frameCount(ctx, s.id);
      if ((req.body?.timelapse ?? true) && frames >= 2) {
        ctx.timelapse.start(s.id, req.body?.fps ?? defaultFps(frames));
      }
      return sessionJson(ctx, getOwnedSession(ctx, userId, s.id));
    },
  );

  /** Abandons a running session: it won't count toward stats or streaks. Frames are deleted. */
  app.post<{ Params: { id: string } }>('/v1/sessions/:id/cancel', { schema: { params: idParams } }, async (req) => {
    const userId = requireUser(db, req);
    const s = getOwnedSession(ctx, userId, req.params.id);
    if (s.status !== 'active' && s.status !== 'paused') {
      throw conflict('invalid_state', `Can't cancel a ${s.status} session`);
    }
    const now = ctx.now();
    const openPause = s.paused_at != null ? now - s.paused_at : 0;
    db.exec('BEGIN');
    try {
      db.prepare(
        `UPDATE sessions SET status = 'cancelled', ended_at = ?, paused_ms = paused_ms + ?, paused_at = NULL
         WHERE id = ?`,
      ).run(now, openPause, s.id);
      db.prepare('DELETE FROM frames WHERE session_id = ?').run(s.id);
      db.exec('COMMIT');
    } catch (err) {
      db.exec('ROLLBACK');
      throw err;
    }
    await ctx.storage.removeSession(s.id);
    return sessionJson(ctx, getOwnedSession(ctx, userId, s.id));
  });

  /** (Re-)renders the timelapse of a completed session, e.g. after a failure or at a different speed. */
  app.post<{ Params: { id: string }; Body: { fps?: number } | undefined }>(
    '/v1/sessions/:id/timelapse',
    {
      schema: {
        params: idParams,
        body: { type: 'object', nullable: true, additionalProperties: false, properties: { fps: fpsSchema } },
      },
    },
    async (req, reply) => {
      const userId = requireUser(db, req);
      const s = getOwnedSession(ctx, userId, req.params.id);
      if (s.status !== 'completed') throw conflict('invalid_state', 'End the session before rendering its timelapse');
      if (s.timelapse_status === 'rendering') throw conflict('render_in_progress', 'Timelapse is already rendering');
      const frames = frameCount(ctx, s.id);
      if (frames < 2) throw badRequest('A timelapse needs at least 2 frames');
      ctx.timelapse.start(s.id, req.body?.fps ?? defaultFps(frames));
      return reply.status(202).send(sessionJson(ctx, getOwnedSession(ctx, userId, s.id)));
    },
  );

  app.delete<{ Params: { id: string } }>('/v1/sessions/:id', { schema: { params: idParams } }, async (req, reply) => {
    const userId = requireUser(db, req);
    const s = getOwnedSession(ctx, userId, req.params.id);
    if (ctx.timelapse.isRendering(s.id)) throw conflict('render_in_progress', 'Wait for the timelapse to finish');
    db.prepare('DELETE FROM sessions WHERE id = ?').run(s.id); // frames cascade
    await ctx.storage.removeSession(s.id);
    return reply.status(204).send();
  });
}
