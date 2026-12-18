import fs from 'node:fs';
import fsp from 'node:fs/promises';
import path from 'node:path';
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { newId, requireUser } from '../auth.ts';
import { ApiError, badRequest, conflict, notFound } from '../errors.ts';
import type { SessionRow } from '../sessions.ts';
import { frameCount, getOwnedSession, idParams } from './shared.ts';

/** How far outside the session window a frame's capture time may be (clock skew). */
const CAPTURE_SLACK_MS = 60_000;

const isJpeg = (b: Buffer) => b.length > 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff;

export async function frameRoutes(app: FastifyInstance) {
  const { ctx } = app;
  const { db, storage, config } = ctx;

  /**
   * Uploads one timelapse frame (JPEG), either as multipart field `file` or as
   * a raw `image/jpeg` body. `capturedAt` (ISO time) orders frames, so uploads
   * queued while offline can arrive late and out of order.
   */
  app.post<{ Params: { id: string }; Querystring: { capturedAt?: string } }>(
    '/v1/sessions/:id/frames',
    {
      schema: {
        params: idParams,
        querystring: { type: 'object', properties: { capturedAt: { type: 'string', format: 'date-time' } } },
      },
    },
    async (req, reply) => {
      const userId = requireUser(db, req);
      const s = getOwnedSession(ctx, userId, req.params.id);
      assertAcceptsFrames(s);
      if (frameCount(ctx, s.id) >= config.maxFramesPerSession) {
        throw conflict('frame_limit', `Sessions are limited to ${config.maxFramesPerSession} frames`);
      }

      const now = ctx.now();
      const capturedAt = req.query.capturedAt ? Date.parse(req.query.capturedAt) : now;
      const windowEnd = (s.ended_at ?? now) + CAPTURE_SLACK_MS;
      if (capturedAt < s.started_at - CAPTURE_SLACK_MS || capturedAt > windowEnd) {
        throw badRequest('capturedAt is outside the session');
      }

      const image = await readImage(req);
      if (!isJpeg(image)) throw new ApiError(415, 'unsupported_media', 'Frames must be JPEG images');

      const id = newId();
      const file = storage.framePath(s.id, id);
      await fsp.mkdir(path.dirname(file), { recursive: true });
      await fsp.writeFile(file, image);
      db.prepare('INSERT INTO frames (id, session_id, captured_at, bytes, created_at) VALUES (?, ?, ?, ?, ?)').run(
        id,
        s.id,
        capturedAt,
        image.length,
        now,
      );
      return reply.status(201).send(frameJson(s.id, { id, captured_at: capturedAt, bytes: image.length }));
    },
  );

  app.get<{ Params: { id: string } }>('/v1/sessions/:id/frames', { schema: { params: idParams } }, async (req) => {
    const userId = requireUser(db, req);
    const s = getOwnedSession(ctx, userId, req.params.id);
    const rows = db
      .prepare('SELECT id, captured_at, bytes FROM frames WHERE session_id = ? ORDER BY captured_at, id')
      .all(s.id) as unknown as FrameRow[];
    return { frames: rows.map((r) => frameJson(s.id, r)) };
  });

  app.get<{ Params: { id: string; frameId: string } }>('/v1/sessions/:id/frames/:frameId', async (req, reply) => {
    const userId = requireUser(db, req);
    const s = getOwnedSession(ctx, userId, req.params.id);
    const frameId = req.params.frameId.replace(/\.jpg$/, '');
    const row = db.prepare('SELECT id FROM frames WHERE id = ? AND session_id = ?').get(frameId, s.id);
    if (!row) throw notFound('Frame');
    return sendFile(req, reply, storage.framePath(s.id, frameId), 'image/jpeg');
  });

  /** The rendered video. Supports Range requests, which iOS video players require. */
  app.get<{ Params: { id: string } }>(
    '/v1/sessions/:id/timelapse.mp4',
    { schema: { params: idParams } },
    async (req, reply) => {
      const userId = requireUser(db, req);
      const s = getOwnedSession(ctx, userId, req.params.id);
      if (s.timelapse_status !== 'ready') throw notFound('Timelapse');
      return sendFile(req, reply, storage.videoPath(s.id), 'video/mp4');
    },
  );
}

interface FrameRow {
  id: string;
  captured_at: number;
  bytes: number;
}

function frameJson(sessionId: string, r: FrameRow) {
  return {
    id: r.id,
    capturedAt: new Date(r.captured_at).toISOString(),
    bytes: r.bytes,
    url: `/v1/sessions/${sessionId}/frames/${r.id}.jpg`,
  };
}

function assertAcceptsFrames(s: SessionRow) {
  if (s.status === 'cancelled') throw conflict('invalid_state', 'Session was cancelled');
  if (s.timelapse_status === 'rendering' || s.timelapse_status === 'ready') {
    throw conflict('timelapse_rendered', 'Timelapse already rendered; frames are closed');
  }
}

async function readImage(req: FastifyRequest): Promise<Buffer> {
  if (req.isMultipart()) {
    const part = await req.file();
    if (!part) throw badRequest('Missing file field');
    const buf = await part.toBuffer(); // throws 413 past the size limit
    return buf;
  }
  if (Buffer.isBuffer(req.body)) return req.body;
  throw new ApiError(415, 'unsupported_media', 'Send multipart/form-data or image/jpeg');
}

async function sendFile(req: FastifyRequest, reply: FastifyReply, file: string, type: string) {
  let size: number;
  try {
    size = (await fsp.stat(file)).size;
  } catch {
    throw notFound('File');
  }
  reply.header('Content-Type', type).header('Accept-Ranges', 'bytes').header('Cache-Control', 'private, max-age=3600');

  const range = /^bytes=(\d*)-(\d*)$/.exec(req.headers.range ?? '');
  if (!range || (!range[1] && !range[2])) {
    reply.header('Content-Length', size);
    return reply.send(fs.createReadStream(file));
  }

  let start: number;
  let end: number;
  if (range[1]) {
    start = Number(range[1]);
    end = range[2] ? Math.min(Number(range[2]), size - 1) : size - 1;
  } else {
    // suffix range: last N bytes
    start = Math.max(0, size - Number(range[2]));
    end = size - 1;
  }
  if (start >= size || start > end) {
    return reply.status(416).header('Content-Range', `bytes */${size}`).send();
  }
  reply
    .status(206)
    .header('Content-Range', `bytes ${start}-${end}/${size}`)
    .header('Content-Length', end - start + 1);
  return reply.send(fs.createReadStream(file, { start, end }));
}
