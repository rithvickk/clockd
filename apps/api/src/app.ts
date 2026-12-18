import Fastify, { type FastifyInstance } from 'fastify';
import cors from '@fastify/cors';
import multipart from '@fastify/multipart';
import type { Config } from './config.ts';
import { openDb, type Db } from './db.ts';
import { ApiError } from './errors.ts';
import { ffmpegRenderer, resolveFfmpeg, type Renderer } from './timelapse/render.ts';
import { Storage, TimelapseService } from './timelapse/service.ts';
import { userRoutes } from './routes/users.ts';
import { sessionRoutes } from './routes/sessions.ts';
import { frameRoutes } from './routes/frames.ts';
import { statsRoutes } from './routes/stats.ts';

export interface AppContext {
  db: Db;
  config: Config;
  storage: Storage;
  timelapse: TimelapseService;
  /** Injectable clock, so tests can move time forward. */
  now: () => number;
}

export interface BuildOptions {
  renderer?: Renderer;
  now?: () => number;
}

declare module 'fastify' {
  interface FastifyInstance {
    ctx: AppContext;
  }
}

export async function buildApp(config: Config, opts: BuildOptions = {}): Promise<FastifyInstance> {
  const app = Fastify({ logger: config.logger, bodyLimit: 64 * 1024 });

  const db = openDb(config.dbFile);
  const storage = new Storage(config.dataDir);
  const renderer = opts.renderer ?? ffmpegRenderer(resolveFfmpeg(config.ffmpegPath));
  const timelapse = new TimelapseService(db, storage, renderer, (msg, err) => app.log.error({ err }, msg));
  timelapse.recoverInterrupted();

  app.decorate('ctx', { db, config, storage, timelapse, now: opts.now ?? Date.now });

  await app.register(cors, { origin: true });
  await app.register(multipart, { limits: { fileSize: config.maxFrameBytes, files: 1, fields: 4 } });
  // Frames can also be sent as a raw JPEG body (Expo FileSystem BINARY_CONTENT uploads).
  app.addContentTypeParser('image/jpeg', { parseAs: 'buffer', bodyLimit: config.maxFrameBytes }, (_req, body, done) =>
    done(null, body),
  );

  app.setErrorHandler((err: Error & { statusCode?: number; code?: string }, req, reply) => {
    if (err instanceof ApiError) {
      return reply.status(err.statusCode).send({ error: { code: err.code, message: err.message } });
    }
    const status = err.statusCode ?? 500;
    if (status >= 500) {
      req.log.error(err);
      return reply.status(500).send({ error: { code: 'internal', message: 'Something went wrong' } });
    }
    const code = status === 413 ? 'too_large' : status === 400 ? 'bad_request' : (err.code ?? 'error');
    return reply.status(status).send({ error: { code, message: err.message } });
  });

  app.get('/health', async () => ({ ok: true }));

  await app.register(userRoutes);
  await app.register(sessionRoutes);
  await app.register(frameRoutes);
  await app.register(statsRoutes);

  app.addHook('onClose', async () => {
    await timelapse.idle();
    db.close();
  });

  return app;
}
