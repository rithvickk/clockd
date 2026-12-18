import { test, describe, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import type { FastifyInstance } from 'fastify';
import { buildApp } from '../src/app.ts';
import { loadConfig } from '../src/config.ts';
import { resolveFfmpeg, type Renderer } from '../src/timelapse/render.ts';

const MIN = 60_000;
// Smallest useful JPEG header; the fake renderer never decodes it.
const FAKE_JPEG = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0, 0x10, 0x4a, 0x46, 0x49, 0x46, 0, 1, 0xff, 0xd9]);

interface Harness {
  app: FastifyInstance;
  clock: { t: number };
  dataDir: string;
  rendered: Parameters<Renderer>[0][];
  token: string;
  call: (method: string, url: string, body?: unknown, headers?: Record<string, string>) => Promise<any>;
}

async function setup(renderer?: Renderer): Promise<Harness> {
  const dataDir = await fs.mkdtemp(path.join(os.tmpdir(), 'latent-gym-'));
  const clock = { t: Date.parse('2026-03-10T15:00:00Z') };
  const rendered: Parameters<Renderer>[0][] = [];
  const fake: Renderer = async (job) => {
    rendered.push(job);
    await fs.writeFile(job.outPath, 'mp4-bytes-0123456789');
  };
  const app = await buildApp(loadConfig({ dataDir, dbFile: ':memory:', logger: false }), {
    renderer: renderer ?? fake,
    now: () => clock.t,
  });
  const h: Harness = {
    app,
    clock,
    dataDir,
    rendered,
    token: '',
    async call(method, url, body, headers = {}) {
      const res = await app.inject({
        method: method as any,
        url,
        headers: { ...(h.token ? { authorization: `Bearer ${h.token}` } : {}), ...headers },
        ...(Buffer.isBuffer(body) ? { payload: body } : body !== undefined ? { payload: body as object } : {}),
      });
      const json = res.headers['content-type']?.toString().includes('json') ? res.json() : undefined;
      return { status: res.statusCode, body: json, raw: res };
    },
  };
  const user = await h.call('POST', '/v1/users');
  h.token = user.body.token;
  return h;
}

const uploadFrame = (h: Harness, sessionId: string, capturedAt?: number, image = FAKE_JPEG) =>
  h.call(
    'POST',
    `/v1/sessions/${sessionId}/frames${capturedAt ? `?capturedAt=${new Date(capturedAt).toISOString()}` : ''}`,
    image,
    { 'content-type': 'image/jpeg' },
  );

describe('sessions', () => {
  let h: Harness;
  beforeEach(async () => (h = await setup()));
  afterEach(async () => {
    await h.app.close();
    await fs.rm(h.dataDir, { recursive: true, force: true });
  });

  test('rejects requests without a valid token', async () => {
    h.token = 'nope';
    const res = await h.call('GET', '/v1/sessions/active');
    assert.equal(res.status, 401);
    assert.equal(res.body.error.code, 'unauthorized');
  });

  test('tracks active time across pauses', async () => {
    const start = await h.call('POST', '/v1/sessions', { gymName: 'Iron Temple', goalMinutes: 60 });
    assert.equal(start.status, 201);
    const id = start.body.id;

    h.clock.t += 20 * MIN;
    assert.equal((await h.call('POST', `/v1/sessions/${id}/pause`)).body.status, 'paused');

    h.clock.t += 5 * MIN; // paused time doesn't count
    let active = (await h.call('GET', '/v1/sessions/active')).body.session;
    assert.equal(active.activeMs, 20 * MIN);
    assert.equal(active.pausedMs, 5 * MIN);

    await h.call('POST', `/v1/sessions/${id}/resume`);
    h.clock.t += 25 * MIN;
    active = (await h.call('GET', '/v1/sessions/active')).body.session;
    assert.equal(active.activeMs, 45 * MIN);
    assert.equal(active.goalReached, false);

    h.clock.t += 15 * MIN;
    const ended = await h.call('POST', `/v1/sessions/${id}/end`);
    assert.equal(ended.body.status, 'completed');
    assert.equal(ended.body.activeMs, 60 * MIN);
    assert.equal(ended.body.goalReached, true);

    // Time stops after the end.
    h.clock.t += 60 * MIN;
    assert.equal((await h.call('GET', `/v1/sessions/${id}`)).body.activeMs, 60 * MIN);
    assert.equal((await h.call('GET', '/v1/sessions/active')).body.session, null);
  });

  test('ending while paused closes the pause', async () => {
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    h.clock.t += 10 * MIN;
    await h.call('POST', `/v1/sessions/${id}/pause`);
    h.clock.t += 10 * MIN;
    const ended = (await h.call('POST', `/v1/sessions/${id}/end`)).body;
    assert.equal(ended.activeMs, 10 * MIN);
    assert.equal(ended.pausedMs, 10 * MIN);
    assert.equal(ended.pausedAt, null);
  });

  test('only one session can run at a time', async () => {
    await h.call('POST', '/v1/sessions');
    const second = await h.call('POST', '/v1/sessions');
    assert.equal(second.status, 409);
    assert.equal(second.body.error.code, 'session_already_running');
  });

  test('state transitions are enforced', async () => {
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    assert.equal((await h.call('POST', `/v1/sessions/${id}/resume`)).status, 409);
    await h.call('POST', `/v1/sessions/${id}/end`);
    assert.equal((await h.call('POST', `/v1/sessions/${id}/end`)).status, 409);
    assert.equal((await h.call('POST', `/v1/sessions/${id}/pause`)).status, 409);
  });

  test("users can't see each other's sessions", async () => {
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    h.token = (await h.call('POST', '/v1/users')).body.token;
    assert.equal((await h.call('GET', `/v1/sessions/${id}`)).status, 404);
  });

  test('history pages newest first and hides cancelled sessions', async () => {
    const ids: string[] = [];
    for (let i = 0; i < 3; i++) {
      const id = (await h.call('POST', '/v1/sessions')).body.id;
      ids.push(id);
      h.clock.t += 30 * MIN;
      await h.call('POST', `/v1/sessions/${id}/end`);
      h.clock.t += MIN;
    }
    const cancelled = (await h.call('POST', '/v1/sessions')).body.id;
    await h.call('POST', `/v1/sessions/${cancelled}/cancel`);

    const page1 = (await h.call('GET', '/v1/sessions?limit=2')).body;
    assert.deepEqual(page1.sessions.map((s: any) => s.id), [ids[2], ids[1]]);
    const page2 = (await h.call('GET', `/v1/sessions?limit=2&before=${page1.nextBefore}`)).body;
    assert.deepEqual(page2.sessions.map((s: any) => s.id), [ids[0]]);
    assert.equal(page2.nextBefore, null);
  });

  test('patch updates details', async () => {
    const id = (await h.call('POST', '/v1/sessions', { note: 'legs' })).body.id;
    const patched = (await h.call('PATCH', `/v1/sessions/${id}`, { gymName: 'Home', goalMinutes: null })).body;
    assert.equal(patched.gymName, 'Home');
    assert.equal(patched.note, 'legs');
    assert.equal(patched.goalMs, null);
  });
});

describe('frames and timelapse', () => {
  let h: Harness;
  beforeEach(async () => (h = await setup()));
  afterEach(async () => {
    await h.app.close();
    await fs.rm(h.dataDir, { recursive: true, force: true });
  });

  test('frames render in capture order once the session ends', async () => {
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    const t0 = h.clock.t;
    h.clock.t += 10 * MIN;
    // Uploaded out of order, as a phone flushing an offline queue would.
    const late = await uploadFrame(h, id, t0 + 2 * MIN);
    const early = await uploadFrame(h, id, t0 + 1 * MIN);
    assert.equal(late.status, 201);

    const listed = (await h.call('GET', `/v1/sessions/${id}/frames`)).body.frames;
    assert.deepEqual(listed.map((f: any) => f.id), [early.body.id, late.body.id]);

    const ended = (await h.call('POST', `/v1/sessions/${id}/end`, { fps: 12 })).body;
    assert.equal(ended.timelapse.status, 'rendering');
    await h.app.ctx.timelapse.idle();

    assert.equal(h.rendered.length, 1);
    assert.equal(h.rendered[0]!.fps, 12);
    assert.ok(h.rendered[0]!.framePaths[0]!.includes(early.body.id));

    const done = (await h.call('GET', `/v1/sessions/${id}`)).body;
    assert.equal(done.timelapse.status, 'ready');
    assert.equal(done.timelapse.frameCount, 2);

    const video = await h.call('GET', done.timelapse.url);
    assert.equal(video.status, 200);
    assert.equal(video.raw.headers['content-type'], 'video/mp4');

    const partial = await h.call('GET', done.timelapse.url, undefined, { range: 'bytes=0-3' });
    assert.equal(partial.status, 206);
    assert.equal(partial.raw.body, 'mp4-');

    // Frames are closed once rendered.
    assert.equal((await uploadFrame(h, id)).status, 409);
  });

  test('accepts multipart uploads', async () => {
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    const boundary = '----latent';
    const body = Buffer.concat([
      Buffer.from(`--${boundary}\r\nContent-Disposition: form-data; name="file"; filename="f.jpg"\r\nContent-Type: image/jpeg\r\n\r\n`),
      FAKE_JPEG,
      Buffer.from(`\r\n--${boundary}--\r\n`),
    ]);
    const res = await h.call('POST', `/v1/sessions/${id}/frames`, body, {
      'content-type': `multipart/form-data; boundary=${boundary}`,
    });
    assert.equal(res.status, 201);
    const img = await h.call('GET', res.body.url);
    assert.equal(img.status, 200);
    assert.deepEqual(img.raw.rawPayload, FAKE_JPEG);
  });

  test('rejects non-JPEG frames and out-of-window capture times', async () => {
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    assert.equal((await uploadFrame(h, id, undefined, Buffer.from('not an image'))).status, 415);
    assert.equal((await uploadFrame(h, id, h.clock.t - 60 * MIN)).status, 400);
  });

  test('no render with fewer than 2 frames or when opted out', async () => {
    const a = (await h.call('POST', '/v1/sessions')).body.id;
    await uploadFrame(h, a);
    assert.equal((await h.call('POST', `/v1/sessions/${a}/end`)).body.timelapse.status, 'none');

    const b = (await h.call('POST', '/v1/sessions')).body.id;
    await uploadFrame(h, b);
    await uploadFrame(h, b);
    assert.equal((await h.call('POST', `/v1/sessions/${b}/end`, { timelapse: false })).body.timelapse.status, 'none');
    // ...and can be rendered later on request.
    assert.equal((await h.call('POST', `/v1/sessions/${b}/timelapse`)).status, 202);
    await h.app.ctx.timelapse.idle();
    assert.equal((await h.call('GET', `/v1/sessions/${b}`)).body.timelapse.status, 'ready');
  });

  test('a failed render is reported and can be retried', async () => {
    await h.app.close();
    let fail = true;
    h = await setup(async (job) => {
      if (fail) throw new Error('boom');
      await fs.writeFile(job.outPath, 'ok');
    });
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    await uploadFrame(h, id);
    await uploadFrame(h, id);
    await h.call('POST', `/v1/sessions/${id}/end`);
    await h.app.ctx.timelapse.idle();
    const failed = (await h.call('GET', `/v1/sessions/${id}`)).body.timelapse;
    assert.equal(failed.status, 'failed');
    assert.equal(failed.error, 'boom');

    fail = false;
    await h.call('POST', `/v1/sessions/${id}/timelapse`);
    await h.app.ctx.timelapse.idle();
    assert.equal((await h.call('GET', `/v1/sessions/${id}`)).body.timelapse.status, 'ready');
  });

  test('delete removes the session and its files', async () => {
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    await uploadFrame(h, id);
    assert.equal((await h.call('DELETE', `/v1/sessions/${id}`)).status, 204);
    assert.equal((await h.call('GET', `/v1/sessions/${id}`)).status, 404);
    await assert.rejects(fs.access(path.join(h.dataDir, 'sessions', id)));
  });
});

describe('stats', () => {
  let h: Harness;
  beforeEach(async () => (h = await setup()));
  afterEach(async () => {
    await h.app.close();
    await fs.rm(h.dataDir, { recursive: true, force: true });
  });

  async function workout(startIso: string, minutes: number) {
    h.clock.t = Date.parse(startIso);
    const id = (await h.call('POST', '/v1/sessions')).body.id;
    h.clock.t += minutes * MIN;
    await h.call('POST', `/v1/sessions/${id}/end`);
  }

  test('totals, daily buckets and streaks in the user time zone', async () => {
    // New York is UTC-4 in late March. 02:00Z on the 21st is still the 20th there.
    await workout('2026-03-18T22:00:00Z', 60); // Mar 18
    await workout('2026-03-19T22:00:00Z', 45); // Mar 19
    await workout('2026-03-21T02:00:00Z', 30); // Mar 20 (NY)
    await workout('2026-03-21T14:00:00Z', 5); //  Mar 21, too short for streak
    h.clock.t = Date.parse('2026-03-21T16:00:00Z');

    const ny = (await h.call('GET', '/v1/stats?tz=America/New_York&days=4')).body;
    assert.equal(ny.completedSessions, 4);
    assert.equal(ny.totalActiveMs, 140 * MIN);
    assert.equal(ny.longestSessionMs, 60 * MIN);
    assert.equal(ny.today.date, '2026-03-21');
    assert.equal(ny.today.activeMs, 5 * MIN);
    assert.equal(ny.currentStreakDays, 3); // 18, 19, 20; today not counted yet but doesn't break it
    assert.equal(ny.longestStreakDays, 3);
    assert.deepEqual(
      ny.recentDays.map((d: any) => [d.date, d.activeMs / MIN]),
      [['2026-03-18', 60], ['2026-03-19', 45], ['2026-03-20', 30], ['2026-03-21', 5]],
    );

    // In UTC the third workout lands on the 21st, leaving a gap on the 20th.
    const utc = (await h.call('GET', '/v1/stats')).body;
    assert.equal(utc.currentStreakDays, 1);
    assert.equal(utc.longestStreakDays, 2);
  });

  test('rejects unknown time zones', async () => {
    assert.equal((await h.call('GET', '/v1/stats?tz=Mars/Olympus')).status, 400);
  });
});

const ffmpeg = resolveFfmpeg(process.env.FFMPEG_PATH);
let hasFfmpeg = true;
try {
  execFileSync(ffmpeg, ['-version'], { stdio: 'ignore' });
} catch {
  hasFfmpeg = false;
}

test('renders a real MP4 with ffmpeg', { skip: !hasFfmpeg && 'ffmpeg not available' }, async () => {
  const realApp = await (async () => {
    const dataDir = await fs.mkdtemp(path.join(os.tmpdir(), 'latent-gym-ff-'));
    const app = await buildApp(loadConfig({ dataDir, dbFile: ':memory:', logger: false }));
    return { app, dataDir };
  })();
  const { app, dataDir } = realApp;
  try {
    const token = (await app.inject({ method: 'POST', url: '/v1/users' })).json().token;
    const auth = { authorization: `Bearer ${token}` };
    const id = (await app.inject({ method: 'POST', url: '/v1/sessions', headers: auth })).json().id;

    for (const color of ['red', 'green', 'blue', 'white']) {
      const jpg = execFileSync(ffmpeg, [
        '-loglevel', 'error', '-f', 'lavfi', '-i', `color=c=${color}:s=97x61`,
        '-frames:v', '1', '-f', 'image2', '-c:v', 'mjpeg', 'pipe:1',
      ]);
      const res = await app.inject({
        method: 'POST',
        url: `/v1/sessions/${id}/frames`,
        headers: { ...auth, 'content-type': 'image/jpeg' },
        payload: jpg,
      });
      assert.equal(res.statusCode, 201, res.body);
    }
    await app.inject({ method: 'POST', url: `/v1/sessions/${id}/end`, headers: auth });
    await app.ctx.timelapse.idle();

    const s = (await app.inject({ method: 'GET', url: `/v1/sessions/${id}`, headers: auth })).json();
    assert.equal(s.timelapse.status, 'ready', s.timelapse.error);
    const video = await app.inject({ method: 'GET', url: s.timelapse.url, headers: auth });
    assert.equal(video.rawPayload.subarray(4, 8).toString(), 'ftyp'); // MP4 signature
  } finally {
    await app.close();
    await fs.rm(dataDir, { recursive: true, force: true });
  }
});
