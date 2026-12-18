import type { FastifyInstance } from 'fastify';
import { requireUser } from '../auth.ts';
import { badRequest } from '../errors.ts';
import type { SessionRow } from '../sessions.ts';
import { computeStats, isValidTimeZone } from '../stats.ts';

export async function statsRoutes(app: FastifyInstance) {
  const { db } = app.ctx;

  app.get<{ Querystring: { tz?: string; days?: number } }>(
    '/v1/stats',
    {
      schema: {
        querystring: {
          type: 'object',
          properties: {
            tz: { type: 'string', maxLength: 64 },
            days: { type: 'integer', minimum: 1, maximum: 90, default: 7 },
          },
        },
      },
    },
    async (req) => {
      const userId = requireUser(db, req);
      const tz = req.query.tz ?? 'UTC';
      if (!isValidTimeZone(tz)) throw badRequest(`Unknown time zone "${tz}"`);
      const rows = db
        .prepare(`SELECT * FROM sessions WHERE user_id = ? AND status != 'cancelled'`)
        .all(userId) as unknown as SessionRow[];
      return computeStats(rows, app.ctx.now(), tz, req.query.days ?? 7);
    },
  );
}
