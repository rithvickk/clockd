import type { AppContext } from '../app.ts';
import { notFound } from '../errors.ts';
import { toSessionJson, type SessionRow } from '../sessions.ts';

export function getOwnedSession(ctx: AppContext, userId: string, id: string): SessionRow {
  const row = ctx.db.prepare('SELECT * FROM sessions WHERE id = ? AND user_id = ?').get(id, userId) as
    | SessionRow
    | undefined;
  if (!row) throw notFound('Session');
  return row;
}

export function frameCount(ctx: AppContext, sessionId: string): number {
  const { n } = ctx.db.prepare('SELECT COUNT(*) AS n FROM frames WHERE session_id = ?').get(sessionId) as {
    n: number;
  };
  return n;
}

export function sessionJson(ctx: AppContext, row: SessionRow) {
  return toSessionJson(row, ctx.now(), frameCount(ctx, row.id));
}

export const idParams = {
  type: 'object',
  required: ['id'],
  properties: { id: { type: 'string', format: 'uuid' } },
} as const;
