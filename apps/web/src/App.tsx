import { useEffect, useMemo, useState } from 'react';
import { BottomNav } from './components/BottomNav';
import { LogLiftDrawer } from './components/LogLiftDrawer';
import { PhoneFrame } from './components/PhoneFrame';
import { SessionRecapModal } from './components/SessionRecapModal';
import { ShieldModal } from './components/ShieldModal';
import { TopHeader } from './components/TopHeader';
import {
  createInitialFeedPosts,
  createInitialHistory,
  createInitialLiveFriends,
  DEFAULT_APPS,
  FOCUS_PROFILES,
  GROUP_LEADERBOARD,
  GYMS,
  MANTRAS,
  TRACKS,
} from './data/mockData';
import { useLocalStorage } from './hooks/useLocalStorage';
import { FeedPage } from './pages/FeedPage';
import { GalleryPage } from './pages/GalleryPage';
import { GroupPage } from './pages/GroupPage';
import { HomePage } from './pages/HomePage';
import { ProfilePage } from './pages/ProfilePage';
import {
  AppCategory,
  AppShieldItem,
  CompletedSession,
  FeedPost,
  FocusProfile,
  LiftEntry,
  SessionStatus,
  TabId,
} from './types/clockd';
import { formatLiftLabel, formatSessionTime, pickBestLift } from './utils/format';
import { createGymSceneDataUrl } from './utils/photoAssets';

export function App() {
  const [activeTab, setActiveTab] = useState<TabId>('home');

  // Persisted Session State (bumps storage key to v2 to cleanly reflect new photo/comment schema)
  const [status, setStatus] = useLocalStorage<SessionStatus>('clockd:v2:status', 'idle');
  const [selectedGymId, setSelectedGymId] = useLocalStorage<string>(
    'clockd:v2:gymId',
    GYMS[0].id
  );
  const [sessionStartedAt, setSessionStartedAt] = useLocalStorage<number | null>(
    'clockd:v2:startedAt',
    null
  );
  const [sessionLifts, setSessionLifts] = useLocalStorage<LiftEntry[]>(
    'clockd:v2:sessionLifts',
    []
  );
  const [sessionPhoto, setSessionPhoto] = useLocalStorage<string | null>(
    'clockd:v2:sessionPhoto',
    null
  );
  const [mantraIndex, setMantraIndex] = useLocalStorage<number>('clockd:v2:mantraIdx', 0);
  const [streakDay, setStreakDay] = useLocalStorage<number>('clockd:v2:streakDay', 14);

  // Persisted Music State
  const [trackIndex, setTrackIndex] = useLocalStorage<number>('clockd:v2:trackIdx', 0);
  const [pinnedTrackId, setPinnedTrackId] = useLocalStorage<string | null>(
    'clockd:v2:pinnedTrackId',
    null
  );
  const [isPlaying, setIsPlaying] = useState<boolean>(false);
  const [trackProgressSec, setTrackProgressSec] = useState<number>(38);

  // Persisted App Shield State
  const [apps, setApps] = useLocalStorage<AppShieldItem[]>(
    'clockd:v2:apps',
    DEFAULT_APPS
  );

  // Persisted History & Friends Feed State
  const [history, setHistory] = useLocalStorage<CompletedSession[]>(
    'clockd:v2:history',
    () => createInitialHistory()
  );
  const [feedPosts, setFeedPosts] = useLocalStorage<FeedPost[]>(
    'clockd:v2:feed',
    () => createInitialFeedPosts()
  );

  // Live Friends
  const [liveFriends] = useState(() => createInitialLiveFriends());

  // Modals / Drawers
  const [liftDrawerOpen, setLiftDrawerOpen] = useState(false);
  const [shieldModalOpen, setShieldModalOpen] = useState(false);
  const [recapSessionId, setRecapSessionId] = useState<string | null>(null);

  // Unified 1-second clock tick
  const [nowMs, setNowMs] = useState(() => Date.now());

  useEffect(() => {
    const interval = window.setInterval(() => {
      setNowMs(Date.now());
      setTrackProgressSec((prev) => {
        if (!isPlaying) return prev;
        const activeTrack = TRACKS[trackIndex % TRACKS.length];
        if (prev + 1 >= activeTrack.durationSec) {
          setTrackIndex((idx) => (idx + 1) % TRACKS.length);
          return 0;
        }
        return prev + 1;
      });
    }, 1000);
    return () => window.clearInterval(interval);
  }, [isPlaying, trackIndex, setTrackIndex]);

  const selectedGym = useMemo(
    () => GYMS.find((g) => g.id === selectedGymId) ?? GYMS[0],
    [selectedGymId]
  );

  const currentTrack = TRACKS[trackIndex % TRACKS.length];
  const activeMantra = MANTRAS[mantraIndex % MANTRAS.length];

  const elapsedSec =
    status === 'active' && sessionStartedAt
      ? Math.max(0, Math.floor((nowMs - sessionStartedAt) / 1000))
      : 0;

  const blockedCount = apps.filter((a) => !a.allowed).length;

  const recapSession = useMemo(
    () => history.find((s) => s.id === recapSessionId) ?? null,
    [history, recapSessionId]
  );

  const handleClockIn = () => {
    const now = Date.now();
    setNowMs(now);
    setSessionStartedAt(now);
    setSessionLifts([]);
    setSessionPhoto(null);
    setPinnedTrackId(null);
    setStatus('active');
    setIsPlaying(true);
  };

  const handleClockOut = () => {
    const endedAt = Date.now();
    const startedAt = sessionStartedAt ?? endedAt;
    const durationSec = Math.max(1, Math.floor((endedAt - startedAt) / 1000));
    const pinnedTrack =
      TRACKS.find((t) => t.id === pinnedTrackId) ?? currentTrack;
    const nextStreak = streakDay + 1;
    const finalPhoto =
      sessionPhoto ??
      createGymSceneDataUrl('mirror', `${selectedGym.name.toUpperCase()} • DAY ${nextStreak}`);

    const completed: CompletedSession = {
      id: `sess-${endedAt}`,
      gymName: selectedGym.name,
      startedAt,
      endedAt,
      durationSec,
      lifts: sessionLifts,
      bestLift: pickBestLift(sessionLifts),
      pinnedTrack,
      mantra: activeMantra,
      streakDay: nextStreak,
      sharedToFeed: false,
      photoDataUrl: finalPhoto,
    };

    setHistory((prev) => [completed, ...prev]);
    setStreakDay(nextStreak);
    setStatus('idle');
    setSessionStartedAt(null);
    setSessionLifts([]);
    setSessionPhoto(null);
    setPinnedTrackId(null);
    setIsPlaying(false);
    setLiftDrawerOpen(false);
    setRecapSessionId(completed.id);
  };

  const handleCycleMantra = () => {
    setMantraIndex((idx) => (idx + 1) % MANTRAS.length);
  };

  const handlePrevTrack = () => {
    setTrackIndex((idx) => (idx - 1 + TRACKS.length) % TRACKS.length);
    setTrackProgressSec(0);
  };

  const handleNextTrack = () => {
    setTrackIndex((idx) => (idx + 1) % TRACKS.length);
    setTrackProgressSec(0);
  };

  const handleTogglePinTrack = () => {
    setPinnedTrackId((prev) => (prev === currentTrack.id ? null : currentTrack.id));
  };

  const handleLogLift = (entry: Omit<LiftEntry, 'id' | 'loggedAt'>) => {
    const newLift: LiftEntry = {
      ...entry,
      id: `lift-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
      loggedAt: Date.now(),
    };
    setSessionLifts((prev) => [newLift, ...prev]);
  };

  const handleRemoveLift = (id: string) => {
    setSessionLifts((prev) => prev.filter((l) => l.id !== id));
  };

  const handleToggleLiftPR = (id: string) => {
    setSessionLifts((prev) =>
      prev.map((l) => (l.id === id ? { ...l, isPR: !l.isPR } : l))
    );
  };

  const handleToggleApp = (id: string) => {
    setApps((prev) =>
      prev.map((app) => (app.id === id ? { ...app, allowed: !app.allowed } : app))
    );
  };

  const handleApplyProfile = (profile: FocusProfile) => {
    const allowedSet = new Set(profile.allowedIds);
    setApps((prev) =>
      prev.map((app) => ({ ...app, allowed: allowedSet.has(app.id) }))
    );
  };

  const handleAddCustomApp = (
    name: string,
    category: AppCategory,
    allowed: boolean
  ) => {
    const custom: AppShieldItem = {
      id: `custom-${Date.now()}`,
      name,
      category,
      allowed,
      iconKey: 'smartphone',
      isCustom: true,
    };
    setApps((prev) => [custom, ...prev]);
  };

  const handleRemoveCustomApp = (id: string) => {
    setApps((prev) => prev.filter((a) => a.id !== id));
  };

  const handlePostToFeed = (sessionId: string) => {
    const target = history.find((s) => s.id === sessionId);
    if (!target || target.sharedToFeed) return;

    const newPost: FeedPost = {
      id: `post-${Date.now()}`,
      authorName: 'Malcolm',
      authorHandle: '@malcolm',
      initials: 'YO',
      isMe: true,
      gymName: target.gymName,
      dateLabel: 'Just now',
      timeRangeLabel: `${formatSessionTime(target.startedAt)} – ${formatSessionTime(
        target.endedAt
      )}`,
      durationSec: target.durationSec,
      bestLiftLabel: formatLiftLabel(target.bestLift),
      topSongLabel: `${target.pinnedTrack.title} — ${target.pinnedTrack.artist}`,
      mantra: target.mantra,
      streakDay: target.streakDay,
      respectCount: 0,
      respectedByMe: false,
      photoDataUrl:
        target.photoDataUrl ??
        createGymSceneDataUrl('mirror', `${target.gymName.toUpperCase()} • PROOF`),
      comments: [],
      createdAt: Date.now(),
    };

    setFeedPosts((prev) => [newPost, ...prev]);
    setHistory((prev) =>
      prev.map((s) => (s.id === sessionId ? { ...s, sharedToFeed: true } : s))
    );
  };

  const handleToggleRespect = (postId: string) => {
    setFeedPosts((prev) =>
      prev.map((post) => {
        if (post.id !== postId) return post;
        const nextRespected = !post.respectedByMe;
        return {
          ...post,
          respectedByMe: nextRespected,
          respectCount: Math.max(0, post.respectCount + (nextRespected ? 1 : -1)),
        };
      })
    );
  };

  const handleAddComment = (postId: string, text: string) => {
    setFeedPosts((prev) =>
      prev.map((post) => {
        if (post.id !== postId) return post;
        return {
          ...post,
          comments: [
            ...post.comments,
            {
              id: `c-${Date.now()}`,
              authorHandle: '@malcolm',
              text,
            },
          ],
        };
      })
    );
  };

  return (
    <PhoneFrame status={status}>
      <TopHeader
        status={status}
        streakDay={streakDay}
        blockedCount={blockedCount}
        onOpenShield={() => setShieldModalOpen(true)}
      />

      {activeTab === 'home' && (
        <HomePage
          status={status}
          elapsedSec={elapsedSec}
          gyms={GYMS}
          selectedGym={selectedGym}
          onSelectGym={setSelectedGymId}
          onClockIn={handleClockIn}
          onClockOut={handleClockOut}
          mantra={activeMantra}
          onCycleMantra={handleCycleMantra}
          currentTrack={currentTrack}
          isPlaying={isPlaying}
          trackProgressSec={trackProgressSec}
          isTrackPinned={pinnedTrackId === currentTrack.id}
          onTogglePlay={() => setIsPlaying((p) => !p)}
          onPrevTrack={handlePrevTrack}
          onNextTrack={handleNextTrack}
          onTogglePinTrack={handleTogglePinTrack}
          sessionLifts={sessionLifts}
          sessionPhoto={sessionPhoto}
          onCapturePhoto={setSessionPhoto}
          onOpenLiftDrawer={() => setLiftDrawerOpen(true)}
          onRemoveLift={handleRemoveLift}
          onToggleLiftPR={handleToggleLiftPR}
          liveFriendsCount={liveFriends.length}
          blockedCount={blockedCount}
          onOpenShield={() => setShieldModalOpen(true)}
          onNavigateGroup={() => setActiveTab('group')}
        />
      )}

      {activeTab === 'profile' && (
        <ProfilePage
          streakDay={streakDay}
          history={history}
          friendsCount={GROUP_LEADERBOARD.length - 1}
        />
      )}

      {activeTab === 'feed' && (
        <FeedPage
          posts={feedPosts}
          onToggleRespect={handleToggleRespect}
          onAddComment={handleAddComment}
        />
      )}

      {activeTab === 'group' && (
        <GroupPage
          nowMs={nowMs}
          liveFriends={liveFriends}
          members={GROUP_LEADERBOARD}
        />
      )}

      {activeTab === 'gallery' && (
        <GalleryPage
          history={history}
          streakDay={streakDay}
          onSelectSession={(session) => setRecapSessionId(session.id)}
        />
      )}

      <BottomNav
        activeTab={activeTab}
        onSelectTab={setActiveTab}
        status={status}
        liveFriendsCount={liveFriends.length}
      />

      <LogLiftDrawer
        open={liftDrawerOpen}
        onClose={() => setLiftDrawerOpen(false)}
        onLogLift={handleLogLift}
      />

      <ShieldModal
        open={shieldModalOpen}
        onClose={() => setShieldModalOpen(false)}
        status={status}
        apps={apps}
        profiles={FOCUS_PROFILES}
        onToggleApp={handleToggleApp}
        onApplyProfile={handleApplyProfile}
        onAddCustomApp={handleAddCustomApp}
        onRemoveCustomApp={handleRemoveCustomApp}
      />

      <SessionRecapModal
        session={recapSession}
        onClose={() => setRecapSessionId(null)}
        onPostToFeed={handlePostToFeed}
        onGoToFeed={() => {
          setRecapSessionId(null);
          setActiveTab('feed');
        }}
      />
    </PhoneFrame>
  );
}

export default App;
