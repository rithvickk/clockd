import React, { useMemo, useState } from 'react';
import { Award, Camera, Flame, TrendingUp } from 'lucide-react';
import { GlassPill } from '../components/GlassPill';
import { CALENDAR_HEATMAP_DAYS } from '../data/mockData';
import { CalendarDayLog, CompletedSession, ProfileCategory } from '../types/clockd';
import { formatMinutesAsHours } from '../utils/format';

interface ProfilePageProps {
  streakDay: number;
  history: CompletedSession[];
  friendsCount: number;
}

const CATEGORIES: ProfileCategory[] = ['All', 'Clockd In', 'PRs', 'Cardio'];
const WEEKDAYS = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

export const ProfilePage: React.FC<ProfilePageProps> = ({
  streakDay,
  history,
  friendsCount,
}) => {
  const [category, setCategory] = useState<ProfileCategory>('All');
  const [selectedDay, setSelectedDay] = useState<CalendarDayLog | null>(
    CALENDAR_HEATMAP_DAYS[16] // Day 17
  );

  // Merge user's newly completed sessions from this prototype into Today's calendar cell
  const todayDayNum = new Date().getDate();
  const mergedDays = useMemo(() => {
    const extraMinutesToday = Math.round(
      history
        .filter((s) => new Date(s.endedAt).getDate() === todayDayNum)
        .reduce((acc, s) => acc + s.durationSec / 60, 0)
    );

    return CALENDAR_HEATMAP_DAYS.map((d) => {
      if (d.day === todayDayNum && extraMinutesToday > 0) {
        return {
          ...d,
          minutes: Math.max(d.minutes, extraMinutesToday),
          sessions: Math.max(1, d.sessions),
          hasPhoto: true,
        };
      }
      return d;
    });
  }, [history, todayDayNum]);

  const filteredDays = useMemo(() => {
    return mergedDays.map((d) => {
      if (category === 'All') return d;
      if (category === 'Clockd In') return d.hasPhoto ? d : { ...d, minutes: 0, sessions: 0 };
      if (category === 'PRs') return d.hasPR ? d : { ...d, minutes: 0, sessions: 0 };
      if (category === 'Cardio') return d.isCardio ? d : { ...d, minutes: 0, sessions: 0 };
      return d;
    });
  }, [mergedDays, category]);

  const totalSessions = filteredDays.reduce((sum, d) => sum + d.sessions, 0) + (category === 'All' ? 119 : 0);
  const totalMinutes = filteredDays.reduce((sum, d) => sum + d.minutes, 0) + (category === 'All' ? 2260 : 0);
  const activeCount = Math.max(1, filteredDays.filter((d) => d.minutes > 0).length);
  const avgMinutes = Math.round(
    filteredDays.reduce((sum, d) => sum + d.minutes, 0) / activeCount
  );

  const longestMin = Math.max(
    118,
    ...history.map((s) => Math.round(s.durationSec / 60))
  );

  const getHeatCellStyle = (minutes: number) => {
    if (minutes <= 0) {
      return 'bg-[#151517] border-white/[0.06] text-zinc-600';
    }
    if (minutes < 65) {
      return 'bg-[#F2C94C]/35 border-[#F2C94C]/40 text-[#F5F5F5]';
    }
    if (minutes < 95) {
      return 'bg-[#F2C94C]/70 border-[#F2C94C]/75 text-[#0B0B0C] font-semibold';
    }
    return 'bg-[#F2C94C] border-[#F2C94C] text-[#0B0B0C] font-bold shadow-[0_0_12px_rgba(242,201,76,0.28)]';
  };

  return (
    <div className="flex-1 min-h-0 overflow-y-auto no-scrollbar px-4 py-3.5 flex flex-col gap-4">
      {/* Editorial Header */}
      <div className="flex items-end justify-between">
        <div>
          <p className="text-[10px] font-mono-tabular uppercase tracking-[0.18em] text-[#9CA3AF]">
            @malcolm
          </p>
          <h1 className="font-serif-editorial text-[28px] leading-tight text-[#F5F5F5] mt-0.5">
            Every hour, <span className="italic text-[#F2C94C]">counted.</span>
          </h1>
        </div>
        <div className="px-2.5 py-1 rounded-full bg-[#F2C94C]/12 border border-[#F2C94C]/35 flex items-center gap-1.5">
          <Flame className="w-3.5 h-3.5 text-[#F2C94C]" />
          <span className="text-[11px] font-mono-tabular font-semibold text-[#F2C94C]">
            {streakDay}d streak
          </span>
        </div>
      </div>

      {/* Avatar + Quick Stat Row */}
      <section className="rounded-2xl bg-[#151517] border border-white/[0.08] p-3.5 flex items-center gap-3.5">
        <div className="w-14 h-14 rounded-full bg-gradient-to-br from-[#F2C94C]/35 via-zinc-800 to-[#0B0B0C] border border-[#F2C94C]/45 flex items-center justify-center shrink-0">
          <span className="font-serif-editorial text-2xl text-[#F5F5F5]">M</span>
        </div>
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-1.5">
            <span className="text-sm font-semibold text-[#F5F5F5]">Malcolm</span>
            <span className="w-2 h-2 rounded-full bg-[#F2C94C]" />
          </div>
          <p className="text-[11px] text-[#9CA3AF] mt-0.5">
            Carmichael Gym • Photo-verified streak
          </p>
          <div className="grid grid-cols-3 gap-2 mt-2.5 pt-2 border-t border-white/[0.06]">
            <div>
              <p className="text-xs font-mono-tabular font-semibold text-[#F5F5F5]">
                {friendsCount}
              </p>
              <p className="text-[10px] text-zinc-500">Friends</p>
            </div>
            <div>
              <p className="text-xs font-mono-tabular font-semibold text-[#F5F5F5]">
                {formatMinutesAsHours(totalMinutes)}
              </p>
              <p className="text-[10px] text-zinc-500">All time</p>
            </div>
            <div>
              <p className="text-xs font-mono-tabular font-semibold text-[#F5F5F5]">
                {formatMinutesAsHours(longestMin)}
              </p>
              <p className="text-[10px] text-zinc-500">Longest</p>
            </div>
          </div>
        </div>
      </section>

      {/* Category Filter Pills */}
      <div className="flex gap-1.5 overflow-x-auto no-scrollbar">
        {CATEGORIES.map((cat) => {
          const active = category === cat;
          return (
            <button
              key={cat}
              type="button"
              onClick={() => setCategory(cat)}
              className={`shrink-0 h-8 px-3.5 rounded-full text-xs font-medium border transition-all cursor-pointer ${
                active
                  ? 'bg-[#F5F5F5] text-[#0B0B0C] border-[#F5F5F5]'
                  : 'bg-[#151517] text-[#9CA3AF] border-white/[0.08] hover:text-white'
              }`}
            >
              {cat}
            </button>
          );
        })}
      </div>

      {/* Big KPI Row */}
      <section className="grid grid-cols-3 gap-2 rounded-2xl bg-[#151517] border border-white/[0.08] p-3.5 text-center">
        <div>
          <p className="text-[9px] font-mono-tabular uppercase tracking-[0.16em] text-zinc-500">
            SESSIONS
          </p>
          <p className="font-serif-editorial text-3xl text-[#F5F5F5] mt-1 leading-none tabular-nums">
            {totalSessions}
          </p>
        </div>
        <div className="border-x border-white/[0.06] px-1">
          <p className="text-[9px] font-mono-tabular uppercase tracking-[0.16em] text-zinc-500">
            TOTAL TIME
          </p>
          <p className="font-serif-editorial text-3xl text-[#F5F5F5] mt-1 leading-none tabular-nums">
            {formatMinutesAsHours(totalMinutes)}
          </p>
        </div>
        <div>
          <p className="text-[9px] font-mono-tabular uppercase tracking-[0.16em] text-zinc-500">
            DAILY AVG
          </p>
          <p className="font-serif-editorial text-3xl text-[#F2C94C] mt-1 leading-none tabular-nums">
            {formatMinutesAsHours(avgMinutes)}
          </p>
        </div>
      </section>

      {/* Monthly Calendar Heatmap */}
      <section className="relative rounded-3xl bg-[#151517] border border-white/[0.08] p-4 flex flex-col gap-3">
        <div className="flex items-center justify-between">
          <span className="text-xs font-semibold text-[#F5F5F5]">December 2026</span>
          <span className="text-[10px] font-mono-tabular text-[#9CA3AF]">
            Tap a day to inspect
          </span>
        </div>

        {/* Weekday Headers */}
        <div className="grid grid-cols-7 gap-1.5 text-center">
          {WEEKDAYS.map((w, i) => (
            <span key={i} className="text-[10px] font-mono-tabular text-zinc-500">
              {w}
            </span>
          ))}
        </div>

        {/* Heatmap Grid (Dec 2026 starts on Tuesday -> 2 offset slots) */}
        <div className="grid grid-cols-7 gap-1.5">
          <div />
          <div />
          {filteredDays.map((dayObj) => {
            const isSelected = selectedDay?.day === dayObj.day;
            return (
              <button
                key={dayObj.day}
                type="button"
                onClick={() => setSelectedDay(dayObj)}
                className={`relative aspect-square rounded-lg border text-[11px] font-mono-tabular flex items-center justify-center transition-all cursor-pointer ${getHeatCellStyle(
                  dayObj.minutes
                )} ${isSelected ? 'ring-2 ring-white ring-offset-1 ring-offset-[#151517]' : ''}`}
              >
                {dayObj.day}
                {dayObj.hasPhoto && dayObj.minutes > 0 && (
                  <span className="absolute top-1 right-1 w-1 h-1 rounded-full bg-current opacity-70" />
                )}
              </button>
            );
          })}
        </div>

        {/* Floating Callout Badge */}
        <div className="flex items-center justify-between gap-2 pt-1">
          <GlassPill
            icon={<TrendingUp className="w-3.5 h-3.5 stroke-[2.2]" />}
            title="38% up"
            subtitle="from last month"
            className="flex-1"
          />
          {selectedDay && (
            <div className="rounded-2xl bg-[#0B0B0C] border border-white/[0.08] px-3 py-2 text-right shrink-0">
              <p className="text-[10px] font-mono-tabular text-[#F2C94C]">
                DEC {selectedDay.day} • {selectedDay.minutes > 0 ? `${selectedDay.minutes}m` : 'REST'}
              </p>
              <p className="text-[10px] text-[#9CA3AF] truncate max-w-[110px]">
                {selectedDay.label}
              </p>
            </div>
          )}
        </div>
      </section>

      {/* Streak Verification Note */}
      <div className="rounded-2xl bg-[#151517] border border-white/[0.08] px-3.5 py-2.5 flex items-center justify-between">
        <div className="flex items-center gap-2 text-[11px] text-[#9CA3AF]">
          <Camera className="w-3.5 h-3.5 text-[#F2C94C]" />
          <span>Streak stays active with Proof-of-Lift photo</span>
        </div>
        <Award className="w-3.5 h-3.5 text-[#F2C94C]" />
      </div>
    </div>
  );
};
