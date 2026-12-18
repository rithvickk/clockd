import React from 'react';
import { CalendarDays, Camera, Flame, Grid3X3, Trophy } from 'lucide-react';
import { SessionStatus, TabId } from '../types/clockd';

interface BottomNavProps {
  activeTab: TabId;
  onSelectTab: (tab: TabId) => void;
  status: SessionStatus;
  liveFriendsCount: number;
}

export const BottomNav: React.FC<BottomNavProps> = ({
  activeTab,
  onSelectTab,
  status,
  liveFriendsCount,
}) => {
  const items: { id: TabId; label: string; icon: React.ReactNode; dot?: boolean }[] = [
    {
      id: 'home',
      label: status === 'active' ? 'Clockd' : 'Home',
      icon: <Camera className="w-[17px] h-[17px]" />,
    },
    {
      id: 'profile',
      label: 'Profile',
      icon: <CalendarDays className="w-[17px] h-[17px]" />,
    },
    {
      id: 'feed',
      label: 'Feed',
      icon: <Flame className="w-[17px] h-[17px]" />,
    },
    {
      id: 'group',
      label: 'Group',
      icon: <Trophy className="w-[17px] h-[17px]" />,
      dot: liveFriendsCount > 0,
    },
    {
      id: 'gallery',
      label: 'Gallery',
      icon: <Grid3X3 className="w-[17px] h-[17px]" />,
    },
  ];

  return (
    <nav className="shrink-0 px-3 pt-2 pb-1.5 border-t border-white/[0.08] bg-[#0B0B0C]/95 backdrop-blur-md">
      <div className="grid grid-cols-5 gap-1">
        {items.map((item) => {
          const isSelected = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectTab(item.id)}
              className={`relative h-11 rounded-full flex flex-col items-center justify-center gap-0.5 transition-all cursor-pointer ${
                isSelected
                  ? 'bg-[#F5F5F5] text-[#0B0B0C] shadow-[0_4px_16px_rgba(255,255,255,0.12)]'
                  : 'text-zinc-500 hover:text-zinc-200'
              }`}
            >
              <div className="relative flex items-center justify-center">
                {item.icon}
                {item.dot && !isSelected && (
                  <span className="absolute -top-0.5 -right-1.5 w-1.5 h-1.5 rounded-full bg-[#F2C94C]" />
                )}
              </div>
              <span className="text-[9px] font-medium tracking-wide leading-none">
                {item.label}
              </span>
            </button>
          );
        })}
      </div>
    </nav>
  );
};
