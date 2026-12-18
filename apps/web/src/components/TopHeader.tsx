import React from 'react';
import { Flame, Shield } from 'lucide-react';
import { SessionStatus } from '../types/clockd';

interface TopHeaderProps {
  status: SessionStatus;
  streakDay: number;
  blockedCount: number;
  onOpenShield: () => void;
}

export const TopHeader: React.FC<TopHeaderProps> = ({
  status,
  streakDay,
  blockedCount,
  onOpenShield,
}) => {
  const isActive = status === 'active';

  return (
    <header className="shrink-0 px-5 pt-1.5 pb-2.5 flex items-center justify-between border-b border-white/[0.06] bg-[#0B0B0C]">
      <div className="flex items-center gap-2">
        <span
          className={`w-2 h-2 rounded-full transition-colors duration-300 ${
            isActive
              ? 'bg-[#F2C94C] animate-clockd-pulse shadow-[0_0_10px_rgba(242,201,76,0.75)]'
              : 'bg-zinc-600'
          }`}
        />
        <span className="font-serif-editorial text-[22px] leading-none text-[#F5F5F5]">
          Clockd.
        </span>
        {isActive && (
          <span className="text-[9px] font-mono-tabular uppercase tracking-[0.16em] px-1.5 py-0.5 rounded bg-[#F2C94C]/12 text-[#F2C94C] border border-[#F2C94C]/30">
            LIVE
          </span>
        )}
      </div>

      <div className="flex items-center gap-2">
        <button
          type="button"
          onClick={onOpenShield}
          className="h-7 px-2.5 rounded-full bg-[#151517] border border-white/[0.08] hover:border-[#F2C94C]/40 text-[11px] font-medium text-zinc-300 flex items-center gap-1.5 transition-colors cursor-pointer"
          title="Configure App Shield"
        >
          <Shield className={`w-3 h-3 ${isActive ? 'text-[#F2C94C]' : 'text-zinc-400'}`} />
          <span className="font-mono-tabular">{blockedCount}</span>
        </button>

        <div className="h-7 px-2.5 rounded-full bg-[#151517] border border-white/[0.08] flex items-center gap-1.5">
          <Flame
            className={`w-3 h-3 ${
              isActive ? 'text-[#F2C94C]' : 'text-[#E5B83B]/80'
            }`}
          />
          <span className="text-[11px] font-mono-tabular font-medium tracking-wider text-zinc-200">
            DAY {streakDay}
          </span>
        </div>
      </div>
    </header>
  );
};
