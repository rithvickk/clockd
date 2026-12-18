import crypto from 'node:crypto';
import type { FastifyRequest } from 'fastify';
import type { Db } from './db.ts';
import { ApiError } from './errors.ts';

/**
 * Anonymous device accounts: the app calls POST /v1/users once, keeps the
 * token in secure storage, and sends it as `Authorization: Bearer <token>`.
 * Only a SHA-256 of the token is stored. Real sign-in can be layered on later
 * by attaching an email/Apple/Google identity to the same user row.
 */

export const newId = () => crypto.randomUUID();
export const newToken = () => crypto.randomBytes(32).toString('base64url');
export const hashToken = (token: string) => crypto.createHash('sha256').update(token).digest('hex');

export function requireUser(db: Db, req: FastifyRequest): string {
  const header = req.headers.authorization ?? '';
  const match = /^Bearer\s+(\S+)$/i.exec(header);
  if (!match) throw new ApiError(401, 'unauthorized', 'Missing bearer token');
  const row = db.prepare('SELECT id FROM users WHERE token_hash = ?').get(hashToken(match[1]!)) as
    | { id: string }
    | undefined;
  if (!row) throw new ApiError(401, 'unauthorized', 'Invalid token');
  return row.id;
}
