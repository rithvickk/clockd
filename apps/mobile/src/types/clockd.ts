export type AppScreen = 'feed' | 'camera' | 'workout' | 'profile';

export interface CheckInPost {
  id: string;
  userName: string;
  initials: string;
  avatarColor: string;
  gymName: string;
  timeSpentLabel: string;
  durationMinutes: number;
  streakDays: number;
  caption: string;
  photoUri: string;
  frontPipUri?: string;
  isLive: boolean;
  postedAtLabel: string;
}

export interface DailyGymHours {
  day: string;
  hours: number;
}

export interface PastCheckIn {
  id: string;
  dateLabel: string;
  gymName: string;
  durationLabel: string;
  photoUri: string;
}

export interface TrackItem {
  id: string;
  title: string;
  artist: string;
}
