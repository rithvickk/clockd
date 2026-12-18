import path from 'node:path';

export interface Config {
  port: number;
  host: string;
  /** Folder for the SQLite file, frames and rendered videos. */
  dataDir: string;
  /** Use ':memory:' in tests. */
  dbFile: string;
  /** ffmpeg binary. Falls back to ffmpeg-static, then to `ffmpeg` on PATH. */
  ffmpegPath?: string;
  maxFrameBytes: number;
  /** Hard cap on frames per session (≈ 4h at one frame every 5s). */
  maxFramesPerSession: number;
  logger: boolean;
}

export function loadConfig(overrides: Partial<Config> = {}): Config {
  const env = process.env;
  const dataDir = path.resolve(overrides.dataDir ?? env.DATA_DIR ?? 'data');
  return {
    port: Number(env.PORT ?? 3000),
    host: env.HOST ?? '0.0.0.0',
    dataDir,
    dbFile: env.DB_FILE ?? path.join(dataDir, 'latent-gym.db'),
    ffmpegPath: env.FFMPEG_PATH || undefined,
    maxFrameBytes: Number(env.MAX_FRAME_BYTES ?? 2 * 1024 * 1024),
    maxFramesPerSession: Number(env.MAX_FRAMES_PER_SESSION ?? 3000),
    logger: env.NODE_ENV !== 'test',
    ...overrides,
  };
}
