import type { FastifyInstance } from 'fastify';
import { hashToken, newId, newToken, requireUser } from '../auth.ts';

export async function userRoutes(app: FastifyInstance) {
  const { db } = app.ctx;

  /** Creates an anonymous account. The token is shown once: store it on the device. */
  app.post('/v1/users', async (_req, reply) => {
    const id = newId();
    const token = newToken();
    db.prepare('INSERT INTO users (id, token_hash, created_at) VALUES (?, ?, ?)').run(
      id,
      hashToken(token),
      app.ctx.now(),
    );
    return reply.status(201).send({ id, token });
  });

  app.get('/v1/me', async (req) => {
    const userId = requireUser(db, req);
    const row = db.prepare('SELECT id, created_at FROM users WHERE id = ?').get(userId) as {
      id: string;
      created_at: number;
    };
    return { id: row.id, createdAt: new Date(row.created_at).toISOString() };
  });
}
