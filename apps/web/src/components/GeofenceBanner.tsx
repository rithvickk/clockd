import React, { useState } from 'react';
import { ChevronDown, MapPin, Navigation, Radio } from 'lucide-react';
import { GymLocation, SessionStatus } from '../types/clockd';

interface GeofenceBannerProps {
  status: SessionStatus;
  gyms: GymLocation[];
  selectedGym: GymLocation;
  onSelectGym: (gymId: string) => void;
  onSimulateEnter: () => void;
}

export const GeofenceBanner: React.FC<GeofenceBannerProps> = ({
  status,
  gyms,
  selectedGym,
  onSelectGym,
  onSimulateEnter,
}) => {
  const [showPicker, setShowPicker] = useState(false);
  const isActive = status === 'active';

  return (
    <div className="relative">
      {isActive ? (
        <div className="w-full rounded-2xl bg-[#151517] border border-[#F2C94C]/30 px-3.5 py-2.5 flex items-center justify-between">
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="w-7 h-7 rounded-xl bg-[#F2C94C]/15 border border-[#F2C94C]/35 flex items-center justify-center shrink-0">
              <Radio className="w-3.5 h-3.5 text-[#F2C94C]" />
            </div>
            <div className="min-w-0">
              <p className="text-xs font-medium text-[#F5F5F5] truncate">
                {selectedGym.name} — Geofence Active
              </p>
              <p className="text-[11px] text-[#9CA3AF] truncate">
                Auto-clocked in • {selectedGym.radiusMeters}m boundary
              </p>
            </div>
          </div>
          <span className="shrink-0 text-[10px] font-mono-tabular uppercase tracking-wider px-2 py-0.5 rounded-full bg-[#F2C94C]/15 text-[#F2C94C] border border-[#F2C94C]/30">
            IN ZONE
          </span>
        </div>
      ) : (
        <div className="rounded-2xl bg-[#151517] border border-white/[0.08] p-2.5 flex flex-col gap-2">
          <div className="flex items-center justify-between px-1">
            <button
              type="button"
              onClick={() => setShowPicker((prev) => !prev)}
              className="flex items-center gap-1.5 text-left group cursor-pointer"
            >
              <MapPin className="w-3.5 h-3.5 text-[#F2C94C]" />
              <span className="text-xs font-medium text-[#F5F5F5] group-hover:text-white transition-colors">
                {selectedGym.name}
              </span>
              <ChevronDown
                className={`w-3.5 h-3.5 text-zinc-500 transition-transform duration-200 ${
                  showPicker ? 'rotate-180' : ''
                }`}
              />
            </button>
            <span className="text-[10px] font-mono-tabular uppercase tracking-wider text-zinc-500">
              GEOFENCE IDLE
            </span>
          </div>

          {showPicker && (
            <div className="rounded-xl bg-[#0B0B0C] border border-white/[0.08] p-1 flex flex-col gap-0.5 animate-fade-slide-up">
              {gyms.map((gym) => {
                const selected = gym.id === selectedGym.id;
                return (
                  <button
                    key={gym.id}
                    type="button"
                    onClick={() => {
                      onSelectGym(gym.id);
                      setShowPicker(false);
                    }}
                    className={`w-full text-left px-2.5 py-2 rounded-lg flex items-center justify-between transition-colors cursor-pointer ${
                      selected
                        ? 'bg-zinc-800/80 text-[#F5F5F5]'
                        : 'text-[#9CA3AF] hover:bg-zinc-900 hover:text-zinc-200'
                    }`}
                  >
                    <div>
                      <p className="text-xs font-medium">{gym.name}</p>
                      <p className="text-[10px] text-zinc-500">{gym.neighborhood}</p>
                    </div>
                    {selected && (
                      <span className="w-1.5 h-1.5 rounded-full bg-[#F2C94C]" />
                    )}
                  </button>
                );
              })}
            </div>
          )}

          <button
            type="button"
            onClick={onSimulateEnter}
            className="w-full h-10 rounded-xl bg-[#F2C94C] hover:bg-[#E5B83B] active:scale-[0.99] text-[#0B0B0C] font-semibold text-xs tracking-wide flex items-center justify-center gap-2 transition-all cursor-pointer"
          >
            <Navigation className="w-3.5 h-3.5 fill-current" />
            <span>Simulate Entering Gym</span>
          </button>
        </div>
      )}
    </div>
  );
};
