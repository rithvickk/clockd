import React from 'react';
import { Disc3, Pause, Pin, Play, SkipBack, SkipForward } from 'lucide-react';
import { Track } from '../types/clockd';
import { formatTrackTime } from '../utils/format';

interface MusicPlayerCardProps {
  track: Track;
  isPlaying: boolean;
  trackProgressSec: number;
  isPinned: boolean;
  onTogglePlay: () => void;
  onPrev: () => void;
  onNext: () => void;
  onTogglePin: () => void;
}

export const MusicPlayerCard: React.FC<MusicPlayerCardProps> = ({
  track,
  isPlaying,
  trackProgressSec,
  isPinned,
  onTogglePlay,
  onPrev,
  onNext,
  onTogglePin,
}) => {
  const progressPct = Math.min(
    100,
    Math.max(0, (trackProgressSec / Math.max(1, track.durationSec)) * 100)
  );

  return (
    <div className="rounded-2xl bg-[#151517] border border-white/[0.08] p-3 flex flex-col gap-2.5">
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-1.5">
          <span className="text-[10px] font-mono-tabular uppercase tracking-[0.16em] text-[#9CA3AF]">
            NOW PLAYING
          </span>
          {isPlaying && (
            <div className="flex items-end gap-[2px] h-3 ml-1" aria-hidden="true">
              <span className="w-[2px] bg-[#F2C94C] rounded-full animate-eq-1" />
              <span className="w-[2px] bg-[#F2C94C] rounded-full animate-eq-2" />
              <span className="w-[2px] bg-[#F2C94C] rounded-full animate-eq-3" />
            </div>
          )}
        </div>

        <button
          type="button"
          onClick={onTogglePin}
          className={`h-6 px-2.5 rounded-full text-[10px] font-medium flex items-center gap-1 border transition-all cursor-pointer ${
            isPinned
              ? 'bg-[#F2C94C]/15 text-[#F2C94C] border-[#F2C94C]/40'
              : 'bg-[#0B0B0C] text-[#9CA3AF] border-white/[0.08] hover:text-[#F5F5F5]'
          }`}
        >
          <Pin className={`w-2.5 h-2.5 ${isPinned ? 'fill-current' : ''}`} />
          <span>{isPinned ? 'Session Track Pinned' : 'Pin Best Song'}</span>
        </button>
      </div>

      <div className="flex items-center gap-3">
        <div
          className={`w-10 h-10 rounded-xl bg-gradient-to-br ${track.coverGradient} border border-white/10 flex flex-col items-center justify-center shrink-0`}
        >
          <Disc3
            className={`w-4 h-4 text-[#F2C94C]/80 ${
              isPlaying ? 'animate-spin' : ''
            }`}
            style={{ animationDuration: '6s' }}
          />
          <span className="text-[7px] font-mono-tabular tracking-widest text-zinc-400">
            {track.coverCode}
          </span>
        </div>

        <div className="min-w-0 flex-1">
          <p className="text-xs font-semibold text-[#F5F5F5] truncate leading-tight">
            {track.title}
          </p>
          <p className="text-[11px] text-[#9CA3AF] truncate mt-0.5">
            {track.artist} • <span className="font-mono-tabular text-zinc-500">{track.bpm} BPM</span>
          </p>
        </div>

        <div className="flex items-center gap-1 shrink-0">
          <button
            type="button"
            onClick={onPrev}
            aria-label="Previous track"
            className="w-7 h-7 rounded-full flex items-center justify-center text-zinc-400 hover:text-white hover:bg-white/5 transition-colors cursor-pointer"
          >
            <SkipBack className="w-3.5 h-3.5 fill-current" />
          </button>
          <button
            type="button"
            onClick={onTogglePlay}
            aria-label={isPlaying ? 'Pause' : 'Play'}
            className="w-8 h-8 rounded-full bg-[#F5F5F5] hover:bg-white text-[#0B0B0C] flex items-center justify-center transition-transform active:scale-95 cursor-pointer"
          >
            {isPlaying ? (
              <Pause className="w-3.5 h-3.5 fill-current" />
            ) : (
              <Play className="w-3.5 h-3.5 fill-current ml-0.5" />
            )}
          </button>
          <button
            type="button"
            onClick={onNext}
            aria-label="Next track"
            className="w-7 h-7 rounded-full flex items-center justify-center text-zinc-400 hover:text-white hover:bg-white/5 transition-colors cursor-pointer"
          >
            <SkipForward className="w-3.5 h-3.5 fill-current" />
          </button>
        </div>
      </div>

      <div className="flex flex-col gap-1">
        <div className="h-1 w-full rounded-full bg-zinc-800 overflow-hidden">
          <div
            className="h-full bg-[#F2C94C] transition-all duration-300 rounded-full"
            style={{ width: `${progressPct}%` }}
          />
        </div>
        <div className="flex justify-between text-[9px] font-mono-tabular text-zinc-500">
          <span>{formatTrackTime(trackProgressSec)}</span>
          <span>{formatTrackTime(track.durationSec)}</span>
        </div>
      </div>
    </div>
  );
};
