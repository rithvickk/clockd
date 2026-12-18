import React, { useState } from 'react';
import {
  AtSign,
  Camera,
  Check,
  Clapperboard,
  FileText,
  Headphones,
  Info,
  Instagram,
  Lock,
  MessageCircle,
  Music,
  Phone,
  PlaySquare,
  Plus,
  ShieldCheck,
  Smartphone,
  Timer,
  Trash2,
} from 'lucide-react';
import { AppCategory, AppShieldItem, FocusProfile, SessionStatus } from '../types/clockd';

interface ShieldPageProps {
  status: SessionStatus;
  apps: AppShieldItem[];
  profiles: FocusProfile[];
  onToggleApp: (id: string) => void;
  onApplyProfile: (profile: FocusProfile) => void;
  onAddCustomApp: (name: string, category: AppCategory, allowed: boolean) => void;
  onRemoveCustomApp: (id: string) => void;
}

function renderAppIcon(iconKey: string, allowed: boolean) {
  const cls = `w-4 h-4 ${allowed ? 'text-[#F2C94C]' : 'text-zinc-500'}`;
  switch (iconKey) {
    case 'music':
      return <Music className={cls} />;
    case 'headphones':
      return <Headphones className={cls} />;
    case 'phone':
      return <Phone className={cls} />;
    case 'timer':
      return <Timer className={cls} />;
    case 'file-text':
      return <FileText className={cls} />;
    case 'camera':
      return <Camera className={cls} />;
    case 'instagram':
      return <Instagram className={cls} />;
    case 'clapperboard':
      return <Clapperboard className={cls} />;
    case 'at-sign':
      return <AtSign className={cls} />;
    case 'play-square':
      return <PlaySquare className={cls} />;
    case 'message-circle':
      return <MessageCircle className={cls} />;
    default:
      return <Smartphone className={cls} />;
  }
}

export const ShieldPage: React.FC<ShieldPageProps> = ({
  status,
  apps,
  profiles,
  onToggleApp,
  onApplyProfile,
  onAddCustomApp,
  onRemoveCustomApp,
}) => {
  const [showAddForm, setShowAddForm] = useState(false);
  const [customName, setCustomName] = useState('');
  const [customCategory, setCustomCategory] = useState<AppCategory>('Custom');
  const [customAllowed, setCustomAllowed] = useState(false);

  const isActive = status === 'active';
  const allowedApps = apps.filter((a) => a.allowed);
  const blockedApps = apps.filter((a) => !a.allowed);

  const isProfileActive = (profile: FocusProfile) => {
    const currentAllowed = new Set(allowedApps.map((a) => a.id));
    if (currentAllowed.size !== profile.allowedIds.length) return false;
    return profile.allowedIds.every((id) => currentAllowed.has(id));
  };

  const handleAdd = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = customName.trim();
    if (!trimmed) return;
    onAddCustomApp(trimmed, customCategory, customAllowed);
    setCustomName('');
    setCustomAllowed(false);
    setShowAddForm(false);
  };

  return (
    <div className="flex-1 min-h-0 overflow-y-auto no-scrollbar px-4 py-3.5 flex flex-col gap-3.5">
      <div className="flex items-center justify-between">
        <span className="text-[11px] font-medium text-[#9CA3AF]">
          Allowed &amp; Blocked Apps
        </span>
        <span
          className={`px-2.5 py-1 rounded-full text-[10px] font-mono-tabular uppercase tracking-wider border ${
            isActive
              ? 'bg-[#F2C94C]/12 text-[#F2C94C] border-[#F2C94C]/35'
              : 'bg-[#151517] text-[#9CA3AF] border-white/[0.08]'
          }`}
        >
          {isActive ? `ENFORCING • ${blockedApps.length} LOCKED` : 'STANDBY'}
        </span>
      </div>

      {/* Subtle iOS Feasibility Note */}
      <div className="rounded-2xl bg-[#151517] border border-white/[0.08] px-3.5 py-2.5 flex items-start gap-2.5">
        <Info className="w-3.5 h-3.5 text-[#F2C94C] shrink-0 mt-0.5" />
        <p className="text-[11px] leading-relaxed text-[#9CA3AF]">
          System-level blocking uses Apple Screen Time &amp; Focus APIs — simulated in this prototype.
        </p>
      </div>

      {/* Focus Profiles */}
      <section className="flex flex-col gap-2">
        <p className="text-[10px] font-mono-tabular uppercase tracking-[0.16em] text-zinc-500 px-0.5">
          PRESET PROFILES
        </p>
        <div className="flex gap-2 overflow-x-auto no-scrollbar pb-0.5">
          {profiles.map((profile) => {
            const active = isProfileActive(profile);
            return (
              <button
                key={profile.id}
                type="button"
                onClick={() => onApplyProfile(profile)}
                className={`shrink-0 w-[166px] text-left rounded-2xl p-3 border transition-all cursor-pointer ${
                  active
                    ? 'bg-[#F2C94C]/12 border-[#F2C94C]/40'
                    : 'bg-[#151517] border-white/[0.08] hover:border-white/20'
                }`}
              >
                <div className="flex items-center justify-between gap-1">
                  <span className="text-xs font-semibold text-[#F5F5F5] truncate">
                    {profile.name}
                  </span>
                  {active && <Check className="w-3.5 h-3.5 text-[#F2C94C] shrink-0" />}
                </div>
                <p className="text-[10px] text-[#9CA3AF] mt-1 line-clamp-2 leading-snug">
                  {profile.description}
                </p>
              </button>
            );
          })}
        </div>
      </section>

      {/* Whitelisted vs Blocked List */}
      <section className="flex flex-col gap-2 pb-3">
        <div className="flex items-center justify-between px-0.5">
          <p className="text-[10px] font-mono-tabular uppercase tracking-[0.16em] text-zinc-500">
            WHITELIST ({allowedApps.length}) • BLOCKED ({blockedApps.length})
          </p>
          <button
            type="button"
            onClick={() => setShowAddForm((prev) => !prev)}
            className="text-[11px] font-medium text-[#F2C94C] hover:text-[#E5B83B] flex items-center gap-1 cursor-pointer"
          >
            <Plus className="w-3.5 h-3.5" />
            <span>Add App</span>
          </button>
        </div>

        {showAddForm && (
          <form
            onSubmit={handleAdd}
            className="rounded-2xl bg-[#151517] border border-white/15 p-3 flex flex-col gap-2.5 animate-fade-slide-up"
          >
            <input
              type="text"
              value={customName}
              onChange={(e) => setCustomName(e.target.value)}
              placeholder="App name (e.g. Strong, Strava, Reddit)"
              className="h-9 px-3 rounded-xl bg-[#0B0B0C] border border-white/10 focus:border-[#F2C94C]/50 focus:outline-none text-xs text-[#F5F5F5]"
            />
            <div className="flex items-center justify-between gap-2">
              <select
                value={customCategory}
                onChange={(e) => setCustomCategory(e.target.value as AppCategory)}
                className="h-8 px-2.5 rounded-lg bg-[#0B0B0C] border border-white/10 text-[11px] text-zinc-300 focus:outline-none"
              >
                <option value="Custom">Custom</option>
                <option value="Utility">Utility</option>
                <option value="Music">Music</option>
                <option value="Social">Social</option>
                <option value="Video">Video</option>
                <option value="Messaging">Messaging</option>
              </select>

              <button
                type="button"
                onClick={() => setCustomAllowed((v) => !v)}
                className={`h-8 px-2.5 rounded-lg border text-[11px] font-medium cursor-pointer ${
                  customAllowed
                    ? 'bg-[#F2C94C]/15 border-[#F2C94C]/40 text-[#F2C94C]'
                    : 'bg-[#0B0B0C] border-white/10 text-[#9CA3AF]'
                }`}
              >
                {customAllowed ? 'Whitelisted' : 'Blocked'}
              </button>

              <button
                type="submit"
                className="h-8 px-3 rounded-lg bg-[#F2C94C] hover:bg-[#E5B83B] text-[#0B0B0C] text-[11px] font-semibold cursor-pointer"
              >
                Add
              </button>
            </div>
          </form>
        )}

        <div className="rounded-2xl bg-[#151517] border border-white/[0.08] divide-y divide-white/[0.06] overflow-hidden">
          {apps.map((app) => (
            <div
              key={app.id}
              className="px-3.5 py-2.5 flex items-center justify-between gap-3"
            >
              <div className="flex items-center gap-3 min-w-0">
                <div
                  className={`w-8 h-8 rounded-xl border flex items-center justify-center shrink-0 ${
                    app.allowed
                      ? 'bg-[#F2C94C]/12 border-[#F2C94C]/30'
                      : 'bg-[#0B0B0C] border-white/[0.08]'
                  }`}
                >
                  {renderAppIcon(app.iconKey, app.allowed)}
                </div>
                <div className="min-w-0">
                  <p className="text-xs font-medium text-[#F5F5F5] truncate">
                    {app.name}
                  </p>
                  <div className="flex items-center gap-1.5 mt-0.5">
                    <span className="text-[10px] text-zinc-500">{app.category}</span>
                    <span className="text-zinc-700">•</span>
                    {app.allowed ? (
                      <span className="text-[10px] font-mono-tabular text-[#F2C94C] flex items-center gap-1">
                        <ShieldCheck className="w-2.5 h-2.5" />
                        Allowed
                      </span>
                    ) : (
                      <span className="text-[10px] font-mono-tabular text-zinc-500 flex items-center gap-1">
                        <Lock className="w-2.5 h-2.5" />
                        {isActive ? 'Locked Now' : 'Blocked'}
                      </span>
                    )}
                  </div>
                </div>
              </div>

              <div className="flex items-center gap-2 shrink-0">
                {app.isCustom && (
                  <button
                    type="button"
                    onClick={() => onRemoveCustomApp(app.id)}
                    aria-label={`Remove ${app.name}`}
                    className="w-7 h-7 rounded-lg flex items-center justify-center text-zinc-600 hover:text-zinc-300 hover:bg-white/5 cursor-pointer"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                )}

                <button
                  type="button"
                  role="switch"
                  aria-checked={app.allowed}
                  aria-label={`Toggle ${app.name} whitelist`}
                  onClick={() => onToggleApp(app.id)}
                  className={`w-10 h-6 rounded-full p-0.5 transition-colors flex items-center cursor-pointer ${
                    app.allowed
                      ? 'bg-[#F2C94C] justify-end'
                      : 'bg-zinc-800 justify-start'
                  }`}
                >
                  <span
                    className={`w-5 h-5 rounded-full shadow-xs ${
                      app.allowed ? 'bg-[#0B0B0C]' : 'bg-zinc-300'
                    }`}
                  />
                </button>
              </div>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
};
