import React from 'react';
import { HardDrive } from 'lucide-react';
import { GlassPill } from '../components/GlassPill';
import { CompletedSession } from '../types/clockd';
import { formatCompactDuration } from '../utils/format';
import { createGymSceneDataUrl } from '../utils/photoAssets';

interface GalleryPageProps {
  history: CompletedSession[];
  streakDay: number;
  onSelectSession: (session: CompletedSession) => void;
}

export const GalleryPage: React.FC<GalleryPageProps> = ({
  history,
  streakDay,
  onSelectSession,
}) => {
  return (
    <div className="relative flex-1 min-h-0 overflow-y-auto no-scrollbar px-3 py-3.5 flex flex-col gap-3.5">
      {/* Editorial Header */}
      <div className="px-1 flex items-end justify-between">
        <div>
          <p className="text-[10px] font-mono-tabular uppercase tracking-[0.18em] text-[#9CA3AF]">
            MEMORY ARCHIVE
          </p>
          <h1 className="font-serif-editorial text-[28px] leading-tight text-[#F5F5F5] mt-0.5">
            Every session, <span className="italic text-[#F2C94C]">saved.</span>
          </h1>
        </div>
        <span className="text-[11px] font-mono-tabular text-[#9CA3AF]">
          {history.length} snaps
        </span>
      </div>

      {/* Floating Glass Status Pill */}
      <GlassPill
        icon={<HardDrive className="w-3.5 h-3.5 stroke-[2.2]" />}
        title="Saved locally"
        subtitle={`streak active • Day ${streakDay}`}
      />

      {/* Tight 3-Column Mosaic Grid */}
      {history.length === 0 ? (
        <div className="rounded-2xl bg-[#151517] border border-white/[0.08] p-8 text-center text-xs text-[#9CA3AF]">
          Snap your first Proof of Lift during a session to build your visual archive.
        </div>
      ) : (
        <div className="grid grid-cols-3 gap-1.5 pb-3">
          {history.map((session, idx) => {
            const thumb =
              session.photoDataUrl ??
              createGymSceneDataUrl(
                idx % 2 === 0 ? 'barbell' : 'mirror',
                `DAY ${session.streakDay}`
              );
            return (
              <button
                key={session.id}
                type="button"
                onClick={() => onSelectSession(session)}
                className="group relative aspect-[3/4] rounded-xl overflow-hidden bg-[#151517] border border-white/[0.08] hover:border-[#F2C94C]/60 transition-all cursor-pointer"
              >
                <img
                  src={thumb}
                  alt={`${session.gymName} session`}
                  className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
                />
                <div
                  aria-hidden="true"
                  className="pointer-events-none absolute inset-0 bg-gradient-to-t from-black/80 via-transparent to-transparent"
                />
                <div className="absolute top-1.5 right-1.5 px-1.5 py-0.5 rounded bg-black/65 backdrop-blur-xs text-[8px] font-mono-tabular text-[#F2C94C]">
                  D{session.streakDay}
                </div>
                <span className="absolute bottom-1.5 left-1.5 text-[10px] font-mono-tabular font-semibold text-[#F5F5F5] drop-shadow">
                  {formatCompactDuration(session.durationSec)}
                </span>
              </button>
            );
          })}
        </div>
      )}
    </div>
  );
};
