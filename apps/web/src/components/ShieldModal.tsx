import React from 'react';
import { X } from 'lucide-react';
import { ShieldPage } from '../pages/ShieldPage';
import { AppCategory, AppShieldItem, FocusProfile, SessionStatus } from '../types/clockd';

interface ShieldModalProps {
  open: boolean;
  onClose: () => void;
  status: SessionStatus;
  apps: AppShieldItem[];
  profiles: FocusProfile[];
  onToggleApp: (id: string) => void;
  onApplyProfile: (profile: FocusProfile) => void;
  onAddCustomApp: (name: string, category: AppCategory, allowed: boolean) => void;
  onRemoveCustomApp: (id: string) => void;
}

export const ShieldModal: React.FC<ShieldModalProps> = ({
  open,
  onClose,
  status,
  apps,
  profiles,
  onToggleApp,
  onApplyProfile,
  onAddCustomApp,
  onRemoveCustomApp,
}) => {
  if (!open) return null;

  return (
    <div className="absolute inset-0 z-50 bg-[#0B0B0C] flex flex-col animate-fade-slide-up">
      <div className="shrink-0 px-4 pt-3 pb-2 border-b border-white/[0.08] flex items-center justify-between">
        <div>
          <p className="text-[10px] font-mono-tabular uppercase tracking-[0.18em] text-[#9CA3AF]">
            FOCUS CONTROLS
          </p>
          <h2 className="font-serif-editorial text-2xl text-[#F5F5F5] leading-none mt-0.5">
            App Shield
          </h2>
        </div>
        <button
          type="button"
          onClick={onClose}
          aria-label="Close App Shield"
          className="w-8 h-8 rounded-full bg-[#151517] border border-white/10 flex items-center justify-center text-zinc-400 hover:text-white cursor-pointer"
        >
          <X className="w-4 h-4" />
        </button>
      </div>

      <ShieldPage
        status={status}
        apps={apps}
        profiles={profiles}
        onToggleApp={onToggleApp}
        onApplyProfile={onApplyProfile}
        onAddCustomApp={onAddCustomApp}
        onRemoveCustomApp={onRemoveCustomApp}
      />
    </div>
  );
};
