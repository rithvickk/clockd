import React from 'react';
import { Battery, Wifi } from 'lucide-react';
import { SessionStatus } from '../types/clockd';

interface PhoneFrameProps {
  status: SessionStatus;
  children: React.ReactNode;
}

export const PhoneFrame: React.FC<PhoneFrameProps> = ({ status, children }) => {
  const isActive = status === 'active';

  return (
    <div className="min-h-screen w-full bg-[#060607] text-[#F5F5F5] flex items-center justify-center sm:p-6 relative overflow-hidden">
      {/* Subtle warm ambient backdrop spotlight */}
      <div
        aria-hidden="true"
        className={`pointer-events-none fixed inset-0 transition-opacity duration-700 ${
          isActive ? 'opacity-100' : 'opacity-45'
        }`}
        style={{
          background: isActive
            ? 'radial-gradient(620px circle at 50% 35%, rgba(242, 201, 76, 0.08), transparent 68%)'
            : 'radial-gradient(620px circle at 50% 35%, rgba(255, 255, 255, 0.03), transparent 68%)',
        }}
      />

      {/* Desktop subtle caption */}
      <div className="hidden lg:flex fixed left-8 bottom-8 flex-col gap-1 text-left pointer-events-none select-none">
        <span className="font-serif-editorial text-xl text-[#F5F5F5] tracking-tight">
          Clockd.
        </span>
        <span className="text-[11px] font-mono-tabular text-zinc-500">
          390 × 844 • Client-Side State &amp; LocalStorage
        </span>
      </div>

      {/* Phone chassis (390x844 centered on desktop, full screen on mobile) */}
      <div
        className={`relative w-full h-dvh sm:w-[390px] sm:h-[844px] bg-[#0B0B0C] sm:rounded-[48px] flex flex-col overflow-hidden transition-all duration-500 ${
          isActive
            ? 'sm:ring-1 sm:ring-[#F2C94C]/25 sm:shadow-[0_0_80px_-20px_rgba(242,201,76,0.2),0_25px_70px_rgba(0,0,0,0.88)]'
            : 'sm:ring-1 sm:ring-white/10 sm:shadow-[0_25px_70px_rgba(0,0,0,0.88)]'
        } sm:border sm:border-white/10`}
      >
        {/* Simulated iOS Status Bar */}
        <div className="shrink-0 h-11 px-7 pt-2 flex items-center justify-between select-none z-20 bg-[#0B0B0C]/90 backdrop-blur-md">
          <span className="text-[12px] font-semibold tracking-tight font-mono-tabular text-zinc-200">
            9:41
          </span>

          {/* Dynamic Island Pill */}
          <div
            className={`h-[24px] rounded-full bg-black border transition-all duration-500 flex items-center justify-center px-2.5 gap-1.5 ${
              isActive
                ? 'w-[126px] border-[#F2C94C]/35'
                : 'w-[96px] border-white/10'
            }`}
          >
            {isActive ? (
              <>
                <span className="w-1.5 h-1.5 rounded-full bg-[#F2C94C] animate-clockd-pulse" />
                <span className="text-[9px] font-mono-tabular tracking-[0.18em] text-[#F2C94C] uppercase">
                  LOCKED IN
                </span>
              </>
            ) : (
              <span className="w-2 h-2 rounded-full bg-zinc-900 border border-white/10" />
            )}
          </div>

          <div className="flex items-center gap-1.5 text-zinc-300">
            <Wifi className="w-3.5 h-3.5 stroke-[2]" />
            <Battery className="w-4 h-4 stroke-[2]" />
          </div>
        </div>

        {/* App viewport */}
        <div className="relative flex-1 min-h-0 flex flex-col overflow-hidden">
          {children}
        </div>

        {/* Home Indicator Bar */}
        <div className="shrink-0 h-5 flex items-center justify-center bg-[#0B0B0C] select-none">
          <div className="w-32 h-1 rounded-full bg-zinc-800" />
        </div>
      </div>
    </div>
  );
};
