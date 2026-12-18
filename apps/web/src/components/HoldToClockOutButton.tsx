import React, { useEffect, useRef, useState } from 'react';
import { LockOpen } from 'lucide-react';

interface HoldToClockOutButtonProps {
  onConfirmClockOut: () => void;
}

const HOLD_DURATION_MS = 900;

export const HoldToClockOutButton: React.FC<HoldToClockOutButtonProps> = ({
  onConfirmClockOut,
}) => {
  const [holding, setHolding] = useState(false);
  const [progress, setProgress] = useState(0);
  const [hint, setHint] = useState<string | null>(null);
  const rafRef = useRef<number | null>(null);
  const startTimeRef = useRef<number>(0);
  const completedRef = useRef(false);

  const stopHold = (resetHint: boolean) => {
    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }
    if (!completedRef.current && holding && progress < 1 && resetHint) {
      setHint('Hold for 1s to clock out');
    }
    setHolding(false);
    setProgress(0);
  };

  useEffect(() => {
    if (!hint) return;
    const t = window.setTimeout(() => setHint(null), 1800);
    return () => window.clearTimeout(t);
  }, [hint]);

  useEffect(() => {
    return () => {
      if (rafRef.current !== null) cancelAnimationFrame(rafRef.current);
    };
  }, []);

  const startHold = () => {
    if (holding) return;
    completedRef.current = false;
    setHint(null);
    setHolding(true);
    startTimeRef.current = performance.now();

    const tick = (now: number) => {
      const elapsed = now - startTimeRef.current;
      const pct = Math.min(1, elapsed / HOLD_DURATION_MS);
      setProgress(pct);
      if (pct >= 1) {
        completedRef.current = true;
        setHolding(false);
        setProgress(0);
        onConfirmClockOut();
        return;
      }
      rafRef.current = requestAnimationFrame(tick);
    };

    rafRef.current = requestAnimationFrame(tick);
  };

  return (
    <div className="flex flex-col gap-1">
      <button
        type="button"
        onPointerDown={startHold}
        onPointerUp={() => stopHold(true)}
        onPointerLeave={() => stopHold(false)}
        onPointerCancel={() => stopHold(false)}
        onKeyDown={(e) => {
          if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) {
            e.preventDefault();
            startHold();
          }
        }}
        onKeyUp={(e) => {
          if (e.key === ' ' || e.key === 'Enter') {
            stopHold(true);
          }
        }}
        className="relative w-full h-11 rounded-2xl bg-[#151517] border border-white/10 hover:border-[#F2C94C]/40 overflow-hidden flex items-center justify-center gap-2 text-xs font-medium text-[#F5F5F5] select-none touch-none cursor-pointer transition-colors"
      >
        <span
          aria-hidden="true"
          className="absolute inset-y-0 left-0 bg-[#F2C94C]/20 border-r border-[#F2C94C]/60 transition-none"
          style={{ width: `${progress * 100}%` }}
        />

        <LockOpen
          className={`relative z-10 w-3.5 h-3.5 transition-colors ${
            holding ? 'text-[#F2C94C]' : 'text-[#9CA3AF]'
          }`}
        />
        <span className="relative z-10 tracking-wide">
          {holding
            ? `Unlocking Apps… ${Math.round(progress * 100)}%`
            : 'Hold to Clock Out & Unlock Apps'}
        </span>
      </button>

      <p className="text-center text-[10px] font-mono-tabular text-zinc-500 h-3.5">
        {hint ?? 'Intentional hold prevents accidental exit'}
      </p>
    </div>
  );
};
