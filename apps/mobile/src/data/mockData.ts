import { CheckInPost, DailyGymHours, PastCheckIn, TrackItem } from '../types/clockd';

export const MOTIVATIONAL_LINES: string[] = [
  'Phone down. Lift up.',
  'Earn the rest timer.',
  'One more clean rep.',
  'Show up. Do the work.',
  'Lock in for the next set.',
];

export const MOCK_TRACKS: TrackItem[] = [
  { id: 't1', title: '151 Rum', artist: 'JID' },
  { id: 't2', title: 'DNA.', artist: 'Kendrick Lamar' },
  { id: 't3', title: 'Breathe', artist: 'The Prodigy' },
];

export const MOCK_FEED_POSTS: CheckInPost[] = [
  {
    id: 'p1',
    userName: 'Maya Lin',
    initials: 'ML',
    avatarColor: '#FF6B1A',
    gymName: 'Carmichael Gym',
    timeSpentLabel: '48m live',
    durationMinutes: 48,
    streakDays: 19,
    caption: 'Heavy squat singles before 8am. Zero distractions.',
    photoUri:
      'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=900&q=80',
    frontPipUri:
      'https://images.unsplash.com/photo-1594381898411-846e7d193883?auto=format&fit=crop&w=400&q=80',
    isLive: true,
    postedAtLabel: 'Live now',
  },
  {
    id: 'p2',
    userName: 'Devon Brooks',
    initials: 'DB',
    avatarColor: '#E8590C',
    gymName: 'Ironworks Barbell',
    timeSpentLabel: '1h 12m',
    durationMinutes: 72,
    streakDays: 11,
    caption: 'Deadlifts and weighted dips. Done before noon.',
    photoUri:
      'https://images.unsplash.com/photo-1517836357463-d25dfeac3438?auto=format&fit=crop&w=900&q=80',
    frontPipUri:
      'https://images.unsplash.com/photo-1583454110551-21f2fa2afe61?auto=format&fit=crop&w=400&q=80',
    isLive: true,
    postedAtLabel: 'Live now',
  },
  {
    id: 'p3',
    userName: 'Sora Takahashi',
    initials: 'ST',
    avatarColor: '#FF6B1A',
    gymName: 'Metroflex Club',
    timeSpentLabel: '56m',
    durationMinutes: 56,
    streakDays: 27,
    caption: 'Upper pull + 20m incline walk. Locked in.',
    photoUri:
      'https://images.unsplash.com/photo-1581009146145-b5ef050c2e1e?auto=format&fit=crop&w=900&q=80',
    isLive: false,
    postedAtLabel: '2h ago',
  },
  {
    id: 'p4',
    userName: 'Julian Vance',
    initials: 'JV',
    avatarColor: '#E8590C',
    gymName: 'Foundry Athletics',
    timeSpentLabel: '1h 04m',
    durationMinutes: 64,
    streakDays: 8,
    caption: 'Showed up tired, left better.',
    photoUri:
      'https://images.unsplash.com/photo-1526506118085-60ce8714f8c5?auto=format&fit=crop&w=900&q=80',
    isLive: false,
    postedAtLabel: 'Yesterday',
  },
];

export const MOCK_WEEKLY_HOURS: DailyGymHours[] = [
  { day: 'Mon', hours: 1.2 },
  { day: 'Tue', hours: 0.9 },
  { day: 'Wed', hours: 0.0 },
  { day: 'Thu', hours: 1.4 },
  { day: 'Fri', hours: 1.1 },
  { day: 'Sat', hours: 1.6 },
  { day: 'Sun', hours: 0.8 },
];

export const MOCK_PAST_CHECKINS: PastCheckIn[] = [
  {
    id: 'c1',
    dateLabel: 'Today',
    gymName: 'Carmichael Gym',
    durationLabel: '54m',
    photoUri:
      'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=600&q=80',
  },
  {
    id: 'c2',
    dateLabel: 'Yesterday',
    gymName: 'Carmichael Gym',
    durationLabel: '1h 08m',
    photoUri:
      'https://images.unsplash.com/photo-1517836357463-d25dfeac3438?auto=format&fit=crop&w=600&q=80',
  },
  {
    id: 'c3',
    dateLabel: 'Thu',
    gymName: 'Ironworks',
    durationLabel: '1h 22m',
    photoUri:
      'https://images.unsplash.com/photo-1581009146145-b5ef050c2e1e?auto=format&fit=crop&w=600&q=80',
  },
  {
    id: 'c4',
    dateLabel: 'Tue',
    gymName: 'Carmichael Gym',
    durationLabel: '52m',
    photoUri:
      'https://images.unsplash.com/photo-1526506118085-60ce8714f8c5?auto=format&fit=crop&w=600&q=80',
  },
  {
    id: 'c5',
    dateLabel: 'Mon',
    gymName: 'Carmichael Gym',
    durationLabel: '1h 10m',
    photoUri:
      'https://images.unsplash.com/photo-1571902943202-507ec2618e8f?auto=format&fit=crop&w=600&q=80',
  },
  {
    id: 'c6',
    dateLabel: 'Sun',
    gymName: 'Foundry Athletics',
    durationLabel: '47m',
    photoUri:
      'https://images.unsplash.com/photo-1540497077202-7c8a3999166f?auto=format&fit=crop&w=600&q=80',
  },
];

export const SAMPLE_CAPTURED_PHOTO =
  'https://images.unsplash.com/photo-1571902943202-507ec2618e8f?auto=format&fit=crop&w=900&q=80';
