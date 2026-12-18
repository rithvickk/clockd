import React, { useEffect, useState } from 'react';
import { Hand } from 'lucide-react';
import { GlassPill } from '../components/GlassPill';
import { FriendLive, GroupLeaderboardMember } from '../types/clockd';
import { formatMinutesAsHours, formatStopwatch } from '../utils/format';

interface GroupPageProps {
  nowMs: number;
  liveFriends: FriendLive[];
  members: GroupLeaderboardMember[];
}

const LINE_COLORS = ['#F2C94C', '#E5E7EB', '#9CA3AF', '#D97706', '#52525B'];
const DAYS_LABELS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

export const GroupPage: React.FC<GroupPageProps> = ({
  nowMs,
  liveFriends,
  members,
}) => {
  const [nudgeToast, setNudgeToast] = useState<string | null>(null);
  const [nudgedMap, setNudgedMap] = useState<Record<string, boolean>>({});

  useEffect(() => {
    if (!nudgeToast) return;
    const t = window.setTimeout(() => setNudgeToast(null), 2600);
    return () => window.clearTimeout(t);
  }, [nudgeToast]);

  const handleNudge = (member: GroupLeaderboardMember) => {
    setNudgedMap((prev) => ({ ...prev, [member.id]: true }));
    setNudgeToast(`Nudged ${member.handle}`);
  };

  const maxMinutes = Math.max(...members.map((m) => m.totalMinutes), 1);
  const maxSeriesVal = Math.max(
    ...members.flatMap((m) => m.weeklySeries),
    1
  );

  // SVG chart dimensions
  const svgW = 320;
  const svgH = 112;
  const padX = 10;
  const padY = 10;

  const toPoints = (series: number[]) =>
    series
      .map((val, idx) => {
        const x = padX + (idx / Math.max(1, series.length - 1)) * (svgW - padX * 2);
        const y = svgH - padY - (val / maxSeriesVal) * (svgH - padY * 2);
        return `${x.toFixed(1)},${y.toFixed(1)}`;
      })
      .join(' ');

  return (
    <div className="relative flex-1 min-h-0 overflow-y-auto no-scrollbar px-4 py-3.5 flex flex-col gap-4">
      {/* Editorial Header */}
      <div className="flex items-end justify-between">
        <div>
          <p className="text-[10px] font-mono-tabular uppercase tracking-[0.18em] text-[#9CA3AF]">
            LOCK IN TOGETHER
          </p>
          <h1 className="font-serif-editorial text-[30px] leading-none text-[#F5F5F5] mt-1">
            Lift Group
          </h1>
        </div>
        <span className="text-[11px] font-mono-tabular text-[#9CA3AF]">
          {liveFriends.length} friends locked in
        </span>
      </div>

      {/* Live Now Strip */}
      <section className="rounded-2xl bg-[#151517] border border-white/[0.08] p-3.5 flex flex-col gap-3">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-1.5">
            <span className="w-2 h-2 rounded-full bg-[#F2C94C] animate-clockd-pulse" />
            <span className="text-[11px] font-medium text-[#F5F5F5]">Live now</span>
          </div>
          <span className="text-[10px] font-mono-tabular text-[#9CA3AF]">
            ACTIVE TIMERS
          </span>
        </div>

        <div className="flex items-center gap-4 overflow-x-auto no-scrollbar pb-0.5">
          {liveFriends.map((friend) => {
            const elapsed = Math.max(0, Math.floor((nowMs - friend.startedAt) / 1000));
            return (
              <div
                key={friend.id}
                className="flex flex-col items-center gap-1.5 shrink-0"
              >
                <div className="w-12 h-12 rounded-full p-[2px] bg-gradient-to-tr from-[#F2C94C] via-[#E5B83B] to-amber-200/70 shadow-[0_0_16px_rgba(242,201,76,0.25)]">
                  <div className="w-full h-full rounded-full bg-[#0B0B0C] flex items-center justify-center text-xs font-semibold text-[#F5F5F5]">
                    {friend.initials}
                  </div>
                </div>
                <div className="text-center">
                  <p className="text-[10px] text-[#9CA3AF] truncate max-w-[68px]">
                    {friend.handle}
                  </p>
                  <p className="text-[10px] font-mono-tabular font-semibold text-[#F2C94C]">
                    {formatStopwatch(elapsed)}
                  </p>
                </div>
              </div>
            );
          })}
        </div>
      </section>

      {/* Multi-line Weekly Comparison Chart */}
      <section className="rounded-2xl bg-[#151517] border border-white/[0.08] p-3.5 flex flex-col gap-2">
        <div className="flex items-center justify-between">
          <span className="text-[10px] font-mono-tabular uppercase tracking-[0.16em] text-[#9CA3AF]">
            WEEKLY VOLUME (HOURS)
          </span>
          <span className="text-[10px] font-mono-tabular text-[#F2C94C]">
            TOP: 16.4H
          </span>
        </div>

        <svg
          viewBox={`0 0 ${svgW} ${svgH}`}
          className="w-full h-28 overflow-visible"
          role="img"
          aria-label="Weekly gym hours comparison chart"
        >
          {/* Subtle grid lines */}
          {[0.25, 0.5, 0.75, 1].map((frac) => {
            const y = svgH - padY - frac * (svgH - padY * 2);
            return (
              <line
                key={frac}
                x1={padX}
                y1={y}
                x2={svgW - padX}
                y2={y}
                stroke="rgba(255,255,255,0.06)"
                strokeDasharray="3 3"
              />
            );
          })}

          {members.map((member, idx) => (
            <polyline
              key={member.id}
              fill="none"
              stroke={LINE_COLORS[idx % LINE_COLORS.length]}
              strokeWidth={member.isSelf || idx === 0 ? 2.2 : 1.4}
              strokeOpacity={idx === 0 || member.isSelf ? 1 : 0.65}
              strokeLinecap="round"
              strokeLinejoin="round"
              points={toPoints(member.weeklySeries)}
            />
          ))}
        </svg>

        <div className="flex justify-between px-1 text-[9px] font-mono-tabular text-zinc-500">
          {DAYS_LABELS.map((d) => (
            <span key={d}>{d}</span>
          ))}
        </div>
      </section>

      {/* Ranked Leaderboard Rows */}
      <section className="flex flex-col gap-2 pb-3">
        {members.map((member, idx) => {
          const pct = Math.round((member.totalMinutes / maxMinutes) * 100);
          const color = LINE_COLORS[idx % LINE_COLORS.length];
          const nudged = nudgedMap[member.id];

          return (
            <div
              key={member.id}
              className={`rounded-2xl border p-3 flex flex-col gap-2 ${
                member.isSelf
                  ? 'bg-[#151517] border-[#F2C94C]/35'
                  : 'bg-[#151517] border-white/[0.08]'
              }`}
            >
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2.5 min-w-0">
                  <span className="w-4 text-[11px] font-mono-tabular text-zinc-500">
                    {idx + 1}
                  </span>
                  <div className="w-7 h-7 rounded-full bg-[#0B0B0C] border border-white/10 flex items-center justify-center text-[10px] font-semibold text-[#F5F5F5] shrink-0">
                    {member.initials}
                  </div>
                  <span className="text-xs font-medium text-[#F5F5F5] truncate">
                    {member.handle}
                  </span>

                  {!member.isSelf && !member.isLive && (
                    <button
                      type="button"
                      onClick={() => handleNudge(member)}
                      className={`h-6 px-2.5 rounded-full text-[10px] font-medium border transition-colors cursor-pointer ${
                        nudged
                          ? 'bg-[#F2C94C]/15 border-[#F2C94C]/40 text-[#F2C94C]'
                          : 'bg-[#0B0B0C] border-white/10 hover:border-[#F2C94C]/45 text-zinc-300'
                      }`}
                    >
                      {nudged ? 'Nudged' : 'Nudge'}
                    </button>
                  )}
                </div>

                <span className="text-xs font-mono-tabular font-semibold text-[#F5F5F5] shrink-0">
                  {formatMinutesAsHours(member.totalMinutes)}
                </span>
              </div>

              <div className="h-1.5 w-full rounded-full bg-[#0B0B0C] overflow-hidden">
                <div
                  className="h-full rounded-full transition-all duration-500"
                  style={{ width: `${pct}%`, backgroundColor: color }}
                />
              </div>
            </div>
          );
        })}
      </section>

      {/* Floating Nudge Toast */}
      {nudgeToast && (
        <div className="fixed sm:absolute bottom-20 inset-x-6 z-40 flex justify-center pointer-events-none animate-fade-slide-up">
          <GlassPill
            icon={<Hand className="w-3.5 h-3.5 stroke-[2.2]" />}
            title={nudgeToast}
            subtitle="to lock in"
          />
        </div>
      )}
    </div>
  );
};
