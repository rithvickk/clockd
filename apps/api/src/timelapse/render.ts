import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import fs from 'node:fs/promises';
import path from 'node:path';

export interface RenderJob {
  /** Frame image paths, already in playback order. */
  framePaths: string[];
  fps: number;
  outPath: string;
}

export type Renderer = (job: RenderJob) => Promise<void>;

export function resolveFfmpeg(configured?: string): string {
  if (configured) return configured;
  try {
    const require = createRequire(import.meta.url);
    const bundled = require('ffmpeg-static') as string | null;
    if (bundled) return bundled;
  } catch {
    // optional dependency not installed
  }
  return 'ffmpeg';
}

/**
 * Stitches JPEG frames into an H.264 MP4 using ffmpeg's concat demuxer, so
 * frames can live anywhere and keep their own names. Output is written to a
 * temp file and renamed, so a half-written video is never served.
 */
export function ffmpegRenderer(ffmpegPath: string): Renderer {
  return async ({ framePaths, fps, outPath }) => {
    if (framePaths.length === 0) throw new Error('No frames to render');
    const dir = path.dirname(outPath);
    await fs.mkdir(dir, { recursive: true });

    const listPath = path.join(dir, 'frames.txt');
    const frameDuration = (1 / fps).toFixed(6);
    const quote = (p: string) => `'${p.replace(/\\/g, '/').replace(/'/g, "'\\''")}'`;
    const lines = framePaths.flatMap((p) => [`file ${quote(p)}`, `duration ${frameDuration}`]);
    // The concat demuxer ignores the last entry's duration unless the file is repeated.
    lines.push(`file ${quote(framePaths.at(-1)!)}`);
    await fs.writeFile(listPath, lines.join('\n') + '\n');

    const tmpOut = outPath + '.part.mp4';
    const args = [
      '-y', '-hide_banner', '-loglevel', 'error',
      '-f', 'concat', '-safe', '0', '-i', listPath,
      // Even dimensions + yuv420p so the result plays on every phone.
      '-vf', `scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p`,
      '-r', String(fps),
      '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '23',
      '-movflags', '+faststart',
      tmpOut,
    ];

    try {
      await run(ffmpegPath, args);
      await fs.rename(tmpOut, outPath);
    } finally {
      await fs.rm(listPath, { force: true });
      await fs.rm(tmpOut, { force: true });
    }
  };
}

function run(cmd: string, args: string[]): Promise<void> {
  return new Promise((resolve, reject) => {
    const child = spawn(cmd, args, { stdio: ['ignore', 'ignore', 'pipe'] });
    let stderr = '';
    child.stderr.on('data', (d) => (stderr = (stderr + d).slice(-4000)));
    child.on('error', (err: NodeJS.ErrnoException) =>
      reject(err.code === 'ENOENT' ? new Error(`ffmpeg not found at "${cmd}"`) : err),
    );
    child.on('close', (code) =>
      code === 0 ? resolve() : reject(new Error(`ffmpeg exited with ${code}: ${stderr.trim()}`)),
    );
  });
}
