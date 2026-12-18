import React, { useState } from 'react';
import { Camera, Check, Copy, Download, Send, Sparkles, X } from 'lucide-react';
import { CompletedSession } from '../types/clockd';
import {
  downloadSessionCardPng,
  formatLiftLabel,
  formatSessionDate,
  formatStopwatch,
} from '../utils/format';

interface SessionRecapModalProps {
  session: CompletedSession | null;
  onClose: () => void;
  onPostToFeed: (sessionId: string) => void;
  onGoToFeed: () => void;
}

export const SessionRecapModal: React.FC<SessionRecapModalProps> = ({
  session,
  onClose,
  onPostToFeed,
  onGoToFeed,
}) => {
  const [copied, setCopied] = useState(false);
  const [downloaded, setDownloaded] = useState(false);

  if (!session) return null;

  const handleCopyLink = async () => {
    const shareUrl = `https://clockd.app/s/${session.id}?gym=${encodeURIComponent(
      session.gymName
    )}&time=${session.durationSec}`;
    const summaryText = `CLOCKD • ${session.gymName} • ${formatStopwatch(
      session.durationSec
    )} • ${formatLiftLabel(session.bestLift)} • ${shareUrl}`;
    try {
      await navigator.clipboard.writeText(summaryText);
    } catch {
      // Clipboard fallback
    }
    setCopied(true);
    window.setTimeout(() => setCopied(false), 2000);
  };

  const handleDownload = () => {
    downloadSessionCardPng(session);
    setDownloaded(true);
    window.setTimeout(() => setDownloaded(false), 2200);
  };

  return (
    <div className="absolute inset-0 z-50 bg-[#0B0B0C]/95 backdrop-blur-md flex flex-col p-4 overflow-y-auto no-scrollbar animate-fade-slide-up">
      <div className="flex items-center justify-between mb-3 shrink-0">
        <div className="flex items-center gap-2">
          <span className="w-2 h-2 rounded-full bg-[#F2C94C]" />
          <span className="text-[11px] font-mono-tabular uppercase tracking-[0.18em] text-[#9CA3AF]">
            SESSION RECAP
          </span>
        </div>
        <button
          type="button"
          onClick={onClose}
          aria-label="Close recap"
          className="w-8 h-8 rounded-full bg-[#151517] border border-white/10 flex items-center justify-center text-zinc-400 hover:text-white cursor-pointer"
        >
          <X className="w-4 h-4" />
        </button>
      </div>

      {/* Exportable Latent-style Share Card */}
      <div className="rounded-3xl bg-[#151517] border border-white/10 p-4 flex flex-col gap-4 shadow-2xl relative overflow-hidden">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-[#F2C94C]" />
            <span className="font-serif-editorial text-xl text-[#F5F5F5]">
              Clockd.
            </span>
          </div>
          <span className="px-2.5 py-1 rounded-full bg-[#F2C94C]/12 border border-[#F2C94C]/35 text-[10px] font-mono-tabular text-[#F2C94C] tracking-wider">
            DAY {session.streakDay} STREAK
          </span>
        </div>

        {/* Hero Proof-of-Lift Photo */}
        {session.photoDataUrl && (
          <div className="relative rounded-2xl overflow-hidden border border-white/10 aspect-[4/3] bg-[#0B0B0C]">
            <img
              src={session.photoDataUrl}
              alt="Proof of Lift"
              className="w-full h-full object-cover"
            />
            <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-black/80 via-transparent to-transparent" />
            <div className="absolute bottom-2.5 left-3 right-3 flex items-end justify-between">
              <span className="text-[10px] font-mono-tabular uppercase tracking-widest text-[#F2C94C] flex items-center gap-1">
                <Camera className="w-3 h-3" />
                PROOF OF LIFT
              </span>
              <span className="text-[11px] font-mono-tabular text-[#F5F5F5]">
                {formatSessionDate(session.endedAt)}
              </span>
            </div>
          </div>
        )}

        <div>
          <p className="text-[11px] font-mono-tabular uppercase tracking-wider text-[#9CA3AF]">
            {formatSessionDate(session.endedAt)} • {session.gymName}
          </p>
          <p className="text-[10px] font-mono-tabular uppercase tracking-[0.18em] text-zinc-500 mt-2.5">
            TOTAL TIME LOCKED IN
          </p>
          <p className="text-[40px] leading-none font-mono-tabular font-light tracking-tight text-[#F5F5F5] mt-1">
            {formatStopwatch(session.durationSec)}
          </p>
        </div>

        <div className="h-px bg-white/[0.08]" />

        <div className="flex flex-col gap-3">
          <div>
            <p className="text-[10px] font-mono-tabular uppercase tracking-[0.16em] text-zinc-500">
              BEST LIFT {session.lifts.length > 1 ? `(${session.lifts.length} SETS)` : ''}
            </p>
            <p className="text-sm font-semibold text-[#F5F5F5] mt-0.5">
              {formatLiftLabel(session.bestLift)}
            </p>
          </div>

          <div>
            <p className="text-[10px] font-mono-tabular uppercase tracking-[0.16em] text-zinc-500">
              SOUNDTRACK OF SESSION
            </p>
            <p className="text-sm font-medium text-zinc-200 mt-0.5">
              {session.pinnedTrack.title} —{' '}
              <span className="text-[#9CA3AF]">{session.pinnedTrack.artist}</span>
            </p>
          </div>
        </div>

        <div className="rounded-2xl bg-[#0B0B0C] border border-white/[0.08] px-3.5 py-2.5 flex items-center justify-between gap-2">
          <div className="min-w-0">
            <p className="text-[9px] font-mono-tabular uppercase tracking-[0.18em] text-[#F2C94C]">
              LOCK-IN NOTE
            </p>
            <p className="text-xs font-medium text-zinc-200 mt-0.5 truncate">
              “{session.mantra}”
            </p>
          </div>
          <Sparkles className="w-3.5 h-3.5 text-[#F2C94C]/60 shrink-0" />
        </div>
      </div>

      {/* Action Buttons */}
      <div className="mt-3.5 flex flex-col gap-2 shrink-0 pb-2">
        {!session.sharedToFeed ? (
          <button
            type="button"
            onClick={() => onPostToFeed(session.id)}
            className="w-full h-11 rounded-2xl bg-[#F2C94C] hover:bg-[#E5B83B] text-[#0B0B0C] font-semibold text-xs tracking-wide flex items-center justify-center gap-2 transition-colors cursor-pointer"
          >
            <Send className="w-3.5 h-3.5" />
            <span>Post to Friends Feed</span>
          </button>
        ) : (
          <button
            type="button"
            onClick={onGoToFeed}
            className="w-full h-11 rounded-2xl bg-[#F2C94C]/15 border border-[#F2C94C]/40 text-[#F2C94C] font-semibold text-xs tracking-wide flex items-center justify-center gap-2 transition-colors cursor-pointer"
          >
            <Check className="w-3.5 h-3.5" />
            <span>Posted to Friends Feed — View Live</span>
          </button>
        )}

        <div className="grid grid-cols-2 gap-2">
          <button
            type="button"
            onClick={handleCopyLink}
            className="h-10 rounded-xl bg-[#151517] border border-white/10 hover:border-white/25 text-xs font-medium text-zinc-200 flex items-center justify-center gap-1.5 transition-colors cursor-pointer"
          >
            {copied ? (
              <>
                <Check className="w-3.5 h-3.5 text-[#F2C94C]" />
                <span className="text-[#F2C94C]">Link Copied</span>
              </>
            ) : (
              <>
                <Copy className="w-3.5 h-3.5 text-zinc-400" />
                <span>Copy Share Link</span>
              </>
            )}
          </button>

          <button
            type="button"
            onClick={handleDownload}
            className="h-10 rounded-xl bg-[#151517] border border-white/10 hover:border-white/25 text-xs font-medium text-zinc-200 flex items-center justify-center gap-1.5 transition-colors cursor-pointer"
          >
            {downloaded ? (
              <>
                <Check className="w-3.5 h-3.5 text-[#F2C94C]" />
                <span className="text-[#F2C94C]">Saved PNG</span>
              </>
            ) : (
              <>
                <Download className="w-3.5 h-3.5 text-zinc-400" />
                <span>Download Card</span>
              </>
            )}
          </button>
        </div>
      </div>
    </div>
  );
};
