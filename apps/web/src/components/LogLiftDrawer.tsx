import React, { useState } from 'react';
import { Award, Minus, Plus, X } from 'lucide-react';
import { QUICK_EXERCISES } from '../data/mockData';
import { LiftEntry } from '../types/clockd';

interface LogLiftDrawerProps {
  open: boolean;
  onClose: () => void;
  onLogLift: (entry: Omit<LiftEntry, 'id' | 'loggedAt'>) => void;
}

export const LogLiftDrawer: React.FC<LogLiftDrawerProps> = ({
  open,
  onClose,
  onLogLift,
}) => {
  const [exercise, setExercise] = useState('Bench Press');
  const [weight, setWeight] = useState(185);
  const [unit, setUnit] = useState<'lbs' | 'kg'>('lbs');
  const [reps, setReps] = useState(5);
  const [isPR, setIsPR] = useState(false);

  if (!open) return null;

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const cleaned = exercise.trim();
    if (!cleaned) return;
    onLogLift({
      exercise: cleaned,
      weight: Math.max(0, Number(weight) || 0),
      unit,
      reps: Math.max(1, Number(reps) || 1),
      isPR,
    });
    setIsPR(false);
    onClose();
  };

  return (
    <div className="absolute inset-0 z-40 flex flex-col justify-end bg-black/75 backdrop-blur-xs">
      <div className="absolute inset-0" onClick={onClose} aria-hidden="true" />
      <form
        onSubmit={handleSubmit}
        className="relative z-10 rounded-t-3xl bg-[#151517] border-t border-x border-white/10 p-5 pb-6 flex flex-col gap-4 animate-fade-slide-up"
      >
        <div className="flex items-center justify-between">
          <div>
            <p className="text-[10px] font-mono-tabular uppercase tracking-[0.18em] text-[#9CA3AF]">
              SESSION LOG
            </p>
            <h3 className="font-serif-editorial text-2xl text-[#F5F5F5] leading-none mt-1">
              Log Best Lift
            </h3>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close lift drawer"
            className="w-8 h-8 rounded-full bg-[#0B0B0C] border border-white/10 flex items-center justify-center text-zinc-400 hover:text-white cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="flex flex-col gap-2">
          <label className="text-[11px] font-medium text-[#9CA3AF]">Exercise</label>
          <input
            type="text"
            value={exercise}
            onChange={(e) => setExercise(e.target.value)}
            placeholder="e.g. Bench Press"
            className="h-10 px-3 rounded-xl bg-[#0B0B0C] border border-white/10 focus:border-[#F2C94C]/60 focus:outline-none text-sm text-[#F5F5F5]"
          />
          <div className="flex gap-1.5 overflow-x-auto no-scrollbar py-0.5">
            {QUICK_EXERCISES.map((preset) => {
              const active = exercise.toLowerCase() === preset.toLowerCase();
              return (
                <button
                  key={preset}
                  type="button"
                  onClick={() => setExercise(preset)}
                  className={`shrink-0 h-7 px-2.5 rounded-full text-[11px] border transition-colors cursor-pointer ${
                    active
                      ? 'bg-[#F2C94C] text-[#0B0B0C] border-[#F2C94C] font-semibold'
                      : 'bg-[#0B0B0C] text-[#9CA3AF] border-white/[0.08] hover:text-zinc-200'
                  }`}
                >
                  {preset}
                </button>
              );
            })}
          </div>
        </div>

        <div className="grid grid-cols-2 gap-3">
          <div className="flex flex-col gap-1.5">
            <div className="flex items-center justify-between">
              <label className="text-[11px] font-medium text-[#9CA3AF]">Weight</label>
              <div className="flex rounded-md bg-[#0B0B0C] border border-white/[0.08] p-0.5">
                {(['lbs', 'kg'] as const).map((u) => (
                  <button
                    key={u}
                    type="button"
                    onClick={() => setUnit(u)}
                    className={`px-1.5 py-0.5 text-[10px] font-mono-tabular uppercase rounded cursor-pointer transition-colors ${
                      unit === u
                        ? 'bg-zinc-800 text-[#F5F5F5]'
                        : 'text-zinc-500 hover:text-zinc-300'
                    }`}
                  >
                    {u}
                  </button>
                ))}
              </div>
            </div>
            <div className="h-11 rounded-xl bg-[#0B0B0C] border border-white/10 px-2 flex items-center justify-between">
              <button
                type="button"
                onClick={() => setWeight((w) => Math.max(0, w - 5))}
                className="w-7 h-7 rounded-lg bg-[#151517] hover:bg-zinc-800 flex items-center justify-center text-zinc-300 cursor-pointer"
              >
                <Minus className="w-3.5 h-3.5" />
              </button>
              <input
                type="number"
                min={0}
                value={weight}
                onChange={(e) => setWeight(Math.max(0, Number(e.target.value)))}
                className="w-16 text-center bg-transparent font-mono-tabular text-base font-semibold text-[#F5F5F5] focus:outline-none"
              />
              <button
                type="button"
                onClick={() => setWeight((w) => w + 5)}
                className="w-7 h-7 rounded-lg bg-[#151517] hover:bg-zinc-800 flex items-center justify-center text-zinc-300 cursor-pointer"
              >
                <Plus className="w-3.5 h-3.5" />
              </button>
            </div>
          </div>

          <div className="flex flex-col gap-1.5">
            <label className="text-[11px] font-medium text-[#9CA3AF] leading-[22px]">
              Reps
            </label>
            <div className="h-11 rounded-xl bg-[#0B0B0C] border border-white/10 px-2 flex items-center justify-between">
              <button
                type="button"
                onClick={() => setReps((r) => Math.max(1, r - 1))}
                className="w-7 h-7 rounded-lg bg-[#151517] hover:bg-zinc-800 flex items-center justify-center text-zinc-300 cursor-pointer"
              >
                <Minus className="w-3.5 h-3.5" />
              </button>
              <input
                type="number"
                min={1}
                value={reps}
                onChange={(e) => setReps(Math.max(1, Number(e.target.value)))}
                className="w-12 text-center bg-transparent font-mono-tabular text-base font-semibold text-[#F5F5F5] focus:outline-none"
              />
              <button
                type="button"
                onClick={() => setReps((r) => r + 1)}
                className="w-7 h-7 rounded-lg bg-[#151517] hover:bg-zinc-800 flex items-center justify-center text-zinc-300 cursor-pointer"
              >
                <Plus className="w-3.5 h-3.5" />
              </button>
            </div>
          </div>
        </div>

        <button
          type="button"
          onClick={() => setIsPR((prev) => !prev)}
          className={`h-11 px-3.5 rounded-xl border flex items-center justify-between transition-all cursor-pointer ${
            isPR
              ? 'bg-[#F2C94C]/12 border-[#F2C94C]/45 text-[#F2C94C]'
              : 'bg-[#0B0B0C] border-white/10 text-[#9CA3AF] hover:text-zinc-200'
          }`}
        >
          <div className="flex items-center gap-2">
            <Award className={`w-4 h-4 ${isPR ? 'text-[#F2C94C]' : 'text-zinc-500'}`} />
            <span className="text-xs font-medium">Mark as PR / Best Lift</span>
          </div>
          <span
            className={`w-9 h-5 rounded-full p-0.5 transition-colors flex items-center ${
              isPR ? 'bg-[#F2C94C] justify-end' : 'bg-zinc-800 justify-start'
            }`}
          >
            <span className="w-4 h-4 rounded-full bg-[#0B0B0C] shadow-xs" />
          </span>
        </button>

        <button
          type="submit"
          className="h-11 rounded-xl bg-[#F5F5F5] hover:bg-white text-[#0B0B0C] font-semibold text-sm transition-colors cursor-pointer"
        >
          Save Lift to Session
        </button>
      </form>
    </div>
  );
};
