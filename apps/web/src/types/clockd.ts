export type TabId = 'home' | 'profile' | 'feed' | 'group' | 'gallery';

export type SessionStatus = 'idle' | 'active';

export type ProfileCategory = 'All' | 'Clockd In' | 'PRs' | 'Cardio';

export interface GymLocation {
  id: string;
  name: string;
  neighborhood: string;
  radiusMeters: number;
}

export interface Track {
  id: string;
  title: string;
  artist: string;
  album: string;
  bpm: number;
  durationSec: number;
  coverGradient: string;
  coverCode: string;
}

export interface LiftEntry {
  id: string;
  exercise: string;
  weight: number;
  unit: 'lbs' | 'kg';
  reps: number;
  isPR: boolean;
  loggedAt: number;
}

export type AppCategory = 'Music' | 'Utility' | 'Social' | 'Video' | 'Messaging' | 'Custom';

export interface AppShieldItem {
  id: string;
  name: string;
  category: AppCategory;
  allowed: boolean;
  iconKey: string;
  isCustom?: boolean;
}

export interface FocusProfile {
  id: string;
  name: string;
  description: string;
  allowedIds: string[];
}

export interface CompletedSession {
  id: string;
  gymName: string;
  startedAt: number;
  endedAt: number;
  durationSec: number;
  lifts: LiftEntry[];
  bestLift: LiftEntry | null;
  pinnedTrack: Track;
  mantra: string;
  streakDay: number;
  sharedToFeed: boolean;
  photoDataUrl?: string;
}

export interface FriendLive {
  id: string;
  name: string;
  handle: string;
  initials: string;
  gymName: string;
  startedAt: number;
  trackTitle: string;
  trackArtist: string;
}

export interface FeedComment {
  id: string;
  authorHandle: string;
  text: string;
}

export interface FeedPost {
  id: string;
  authorName: string;
  authorHandle: string;
  initials: string;
  isMe?: boolean;
  gymName: string;
  dateLabel: string;
  timeRangeLabel: string;
  durationSec: number;
  bestLiftLabel: string;
  topSongLabel: string;
  mantra: string;
  streakDay: number;
  respectCount: number;
  respectedByMe: boolean;
  photoDataUrl: string;
  comments: FeedComment[];
  createdAt: number;
}

export interface CalendarDayLog {
  day: number;
  minutes: number;
  sessions: number;
  hasPhoto: boolean;
  hasPR: boolean;
  isCardio: boolean;
  label: string;
}

export interface GroupLeaderboardMember {
  id: string;
  name: string;
  handle: string;
  initials: string;
  totalMinutes: number;
  weeklySeries: number[];
  isSelf?: boolean;
  isLive?: boolean;
}
