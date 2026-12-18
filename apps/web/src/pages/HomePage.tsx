import React from 'react';
import { Award, Dumbbell, Plus, RotateCw, Trash2, Users } from 'lucide-react';
import { GeofenceBanner } from '../components/GeofenceBanner';
import { HoldToClockOutButton } from '../components/HoldToClockOutButton';
import { MusicPlayerCard } from '../components/MusicPlayerCard';
import { ProofCameraCard } from '../components/ProofCameraCard';
import { GymLocation, LiftEntry, SessionStatus, Track } from '../types/clockd';

interface HomePageProps {
  status: SessionStatus;
  elapsedSec: number;
  gyms: GymLocation[];
  selectedGym: GymLocation;
  onSelectGym: (gymId: string) => void;
  onClockIn: () => void;
  onClockOut: () => void;
  mantra: string;
  onCycleMantra: () => void;
  currentTrack: Track;
  isPlaying: boolean;
  trackProgressSec: number;
  isTrackPinned: boolean;
  onTogglePlay: () => void;
  onPrevTrack: () => void;
  onNextTrack: () => void;
  onTogglePinTrack: () => void;
  sessionLifts: LiftEntry[];
  sessionPhoto: string | null;
  onCapturePhoto: (dataUrl: string) => void;
  onOpenLiftDrawer: () => void;
  onRemoveLift: (id: string) => void;
  onToggleLiftPR: (id: string) => void;
  liveFriendsCount: number;
  blockedCount: number;
  onOpenShield: () => void;
  onNavigateGroup: () => void;
}

export const HomePage: React.FC<HomePageProps> = ({
  status,
  elapsedSec,
  gyms,
  selectedGym,
  onSelectGym,
  onClockIn,
  onClockOut,
  mantra,
  onCycleMantra,
  currentTrack,
  isPlaying,
  trackProgressSec,
  isTrackPinned,
  onTogglePlay,
  onPrevTrack,
  onNextTrack,
  onTogglePinTrack,
  sessionLifts,
  sessionPhoto,
  onCapturePhoto,
  onOpenLiftDrawer,
  onRemoveLift,
  onToggleLiftPR,
  liveFriendsCount,
  blockedCount,
  onOpenShield,
  onNavigateGroup,
}) => {
  const isActive = status === 'active';

  return (
    <div className="flex-1 min-h-0 overflow-y-auto no-scrollbar px-4 py-3 flex flex-col gap-3">
      {/* Simulated Geofence Trigger / Active Status */}
      <GeofenceBanner
        status={status}
        gyms={gyms}
        selectedGym={selectedGym}
        onSelectGym={onSelectGym}
        onSimulateEnter={onClockIn}
      />

      {/* Active Friends Strip + Tap-to-Cycle Mantra */}
      <div className="flex items-center justify-between gap-2">
        <button
          type="button"
          onClick={onCycleMantra}
          title="Tap to cycle mantra"
          className="min-w-0 flex-1 h-8 px-3 rounded-full bg-[#151517] border border-white/[0.08] hover:border-white/20 flex items-center justify-between gap-2 transition-colors cursor-pointer"
        >
          <span className="font-serif-editorial italic text-base text-[#F5F5F5] truncate leading-none">
            “{mantra}”
          </span>
          <RotateCw className="w-3 h-3 text-zinc-500 shrink-0" />
        </button>

        <button
          type="button"
          onClick={onNavigateGroup}
          className={`shrink-0 h-8 px-3 rounded-full border flex items-center gap-1.5 text-[11px] font-medium transition-colors cursor-pointer ${
            isActive
              ? 'bg-[#F2C94C]/12 border-[#F2C94C]/35 text-[#F2C94C]'
              : 'bg-[#151517] border-white/[0.08] text-[#9CA3AF] hover:text-white'
          }`}
        >
          <Users className="w-3 h-3" />
          <span>{isActive ? `Clockd • ${liveFriendsCount} live` : `${liveFriendsCount} live`}</span>
        </button>
      </div>

      {/* Centerpiece Latent Vertical Camera / Proof-of-Lift Card */}
      <ProofCameraCard
        status={status}
        elapsedSec={elapsedSec}
        gymName={selectedGym.name}
        blockedCount={blockedCount}
        currentTrack={currentTrack}
        capturedPhoto={sessionPhoto}
        onCapturePhoto={onCapturePhoto}
        onOpenShield={onOpenShield}
        onRequireClockIn={onClockIn}
      />

      {/* Compact Now Playing Music Card */}
      <MusicPlayerCard
        track={currentTrack}
        isPlaying={isPlaying}
        trackProgressSec={trackProgressSec}
        isPinned={isTrackPinned}
        onTogglePlay={onTogglePlay}
        onPrev={onPrevTrack}
        onNext={onNextTrack}
        onTogglePin={onTogglePinTrack}
      />

      {/* Quick Log Best Lift & Session Sets */}
      <section className="rounded-2xl bg-[#151517] border border-white/[0.08] p-3 flex flex-col gap-2.5">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Dumbbell className="w-3.5 h-3.5 text-[#F2C94C]" />
            <span className="text-[10px] font-mono-tabular uppercase tracking-[0.16em] text-[#9CA3AF]">
              LIFTS LOGGED ({sessionLifts.length})
            </span>
          </div>
          <button
            type="button"
            onClick={onOpenLiftDrawer}
            className="h-7 px-3 rounded-full bg-[#F5F5F5] hover:bg-white text-[#0B0B0C] text-[11px] font-semibold flex items-center gap-1 transition-colors cursor-pointer"
          >
            <Plus className="w-3 h-3 stroke-[2.5]" />
            <span>Log Best Lift</span>
          </button>
        </div>

        {sessionLifts.length === 0 ? (
          <button
            type="button"
            onClick={onOpenLiftDrawer}
            className="w-full py-2.5 rounded-xl border border-dashed border-white/10 hover:border-[#F2C94C]/40 text-[11px] text-[#9CA3AF] hover:text-[#F5F5F5] transition-colors cursor-pointer"
          >
            {isActive
              ? 'Tap to record your top set or PR'
              : 'Clock in or pre-log today’s target lift'}
          </button>
        ) : (
          <div className="flex flex-col gap-1.5">
            {sessionLifts.map((lift) => (
              <div
                key={lift.id}
                className="rounded-xl bg-[#0B0B0C] border border-white/[0.08] px-3 py-2 flex items-center justify-between gap-2"
              >
                <div className="min-w-0">
                  <div className="flex items-center gap-1.5">
                    <span className="text-xs font-medium text-[#F5F5F5] truncate">
                      {lift.exercise}
                    </span>
                    {lift.isPR && (
                      <span className="px-1.5 py-0.5 rounded text-[9px] font-mono-tabular font-semibold bg-[#F2C94C]/15 text-[#F2C94C] border border-[#F2C94C]/35">
                        PR
                      </span>
                    )}
                  </div>
                  <p className="text-[11px] font-mono-tabular text-[#9CA3AF]">
                    {lift.weight} {lift.unit} × {lift.reps} reps
                  </p>
                </div>

                <div className="flex items-center gap-1 shrink-0">
                  <button
                    type="button"
                    onClick={() => onToggleLiftPR(lift.id)}
                    title={lift.isPR ? 'Unmark PR' : 'Mark as PR'}
                    className={`w-7 h-7 rounded-lg flex items-center justify-center transition-colors cursor-pointer ${
                      lift.isPR
                        ? 'text-[#F2C94C] bg-[#F2C94C]/12'
                        : 'text-zinc-500 hover:text-zinc-300 hover:bg-white/5'
                    }`}
                  >
                    <Award className="w-3.5 h-3.5" />
                  </button>
                  <button
                    type="button"
                    onClick={() => onRemoveLift(lift.id)}
                    title="Remove lift"
                    className="w-7 h-7 rounded-lg flex items-center justify-center text-zinc-600 hover:text-zinc-300 hover:bg-white/5 transition-colors cursor-pointer"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                </div>
              </div>
            ))}
          </div>
        )}
      </section>

      {/* Hold to Clock Out (only when Active) */}
      {isActive && (
        <div className="pt-0.5 pb-1">
          <HoldToClockOutButton onConfirmClockOut={onClockOut} />
        </div>
      )}
    </div>
  );
};
