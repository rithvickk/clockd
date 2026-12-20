import { Ionicons } from '@expo/vector-icons';
import { StatusBar } from 'expo-status-bar';
import React, { useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { StreakBadge } from './src/components/StreakBadge';
import {
  MOCK_FEED_POSTS,
  MOCK_PAST_CHECKINS,
  MOCK_WEEKLY_HOURS,
} from './src/data/mockData';
import { ActiveWorkoutScreen } from './src/screens/ActiveWorkoutScreen';
import { CameraScreen } from './src/screens/CameraScreen';
import { EntryMomentOverlay } from './src/screens/EntryMomentOverlay';
import { FeedScreen } from './src/screens/FeedScreen';
import { ProfileScreen } from './src/screens/ProfileScreen';
import { ThemeProvider, useClockdTheme } from './src/theme/ThemeContext';
import {
  AppScreen,
  CheckInPost,
  DailyGymHours,
  PastCheckIn,
} from './src/types/clockd';

const ClockdShell: React.FC = () => {
  const { theme, mode, toggleMode } = useClockdTheme();
  const [screen, setScreen] = useState<AppScreen>('feed');
  const [showEntryMoment, setShowEntryMoment] = useState(false);

  const [posts, setPosts] = useState<CheckInPost[]>(MOCK_FEED_POSTS);
  const [weeklyHours, setWeeklyHours] = useState<DailyGymHours[]>(MOCK_WEEKLY_HOURS);
  const [pastCheckIns, setPastCheckIns] = useState<PastCheckIn[]>(MOCK_PAST_CHECKINS);
  const [streakDays, setStreakDays] = useState(14);
  const [hasCheckedInToday, setHasCheckedInToday] = useState(false);

  const [activeWorkoutStartedAt, setActiveWorkoutStartedAt] = useState<number | null>(null);
  const [activePostId, setActivePostId] = useState<string | null>(null);

  const handleEntryContinue = () => {
    setShowEntryMoment(false);
    setScreen('camera');
  };

  const handleCompleteCheckIn = (payload: {
    photoUri: string;
    frontPipUri?: string;
    gymName: string;
    caption: string;
  }) => {
    const newId = `me-${Date.now()}`;
    const nextStreak = hasCheckedInToday ? streakDays : streakDays + 1;

    const newPost: CheckInPost = {
      id: newId,
      userName: 'You',
      initials: 'YO',
      avatarColor: theme.colors.primary,
      gymName: payload.gymName,
      timeSpentLabel: 'Just started',
      durationMinutes: 1,
      streakDays: nextStreak,
      caption: payload.caption,
      photoUri: payload.photoUri,
      frontPipUri: payload.frontPipUri,
      isLive: true,
      postedAtLabel: 'Live now',
    };

    setPosts((prev) => [newPost, ...prev]);
    setPastCheckIns((prev) => [
      {
        id: `ci-${Date.now()}`,
        dateLabel: 'Today',
        gymName: payload.gymName,
        durationLabel: 'Live',
        photoUri: payload.photoUri,
      },
      ...prev,
    ]);
    setStreakDays(nextStreak);
    setHasCheckedInToday(true);
    setActivePostId(newId);
    setActiveWorkoutStartedAt(Date.now());
    setScreen('workout');
  };

  const handleUnlockAndFinish = (elapsedMinutes: number) => {
    const mins = Math.max(1, elapsedMinutes);
    const label = mins >= 60 ? `${Math.floor(mins / 60)}h ${mins % 60}m` : `${mins}m`;

    if (activePostId) {
      setPosts((prev) =>
        prev.map((p) =>
          p.id === activePostId
            ? {
                ...p,
                isLive: false,
                postedAtLabel: 'Just now',
                timeSpentLabel: label,
                durationMinutes: mins,
              }
            : p
        )
      );
    }

    setPastCheckIns((prev) =>
      prev.map((c, idx) => (idx === 0 && c.durationLabel === 'Live' ? { ...c, durationLabel: label } : c))
    );

    const addedHours = Math.max(0.2, Number((mins / 60).toFixed(1)));
    setWeeklyHours((prev) =>
      prev.map((d, idx) =>
        idx === prev.length - 1
          ? { ...d, hours: Number((d.hours + addedHours).toFixed(1)) }
          : d
      )
    );

    setActiveWorkoutStartedAt(null);
    setActivePostId(null);
    setScreen('feed');
  };

  // Active workout is completely distraction-free: only the 4 required elements.
  if (screen === 'workout' && activeWorkoutStartedAt !== null) {
    return (
      <SafeAreaView
        style={[styles.safe, { backgroundColor: theme.colors.background }]}
      >
        <StatusBar style={mode === 'dark' ? 'light' : 'dark'} />
        <ActiveWorkoutScreen
          startedAt={activeWorkoutStartedAt}
          onUnlockAndFinish={handleUnlockAndFinish}
        />
      </SafeAreaView>
    );
  }

  return (
    <SafeAreaView
      style={[styles.safe, { backgroundColor: theme.colors.background }]}
    >
      <StatusBar style={mode === 'dark' ? 'light' : 'dark'} />

      {/* Top Brand Header */}
      <View
        style={[
          styles.header,
          {
            borderBottomColor: theme.colors.border,
            paddingHorizontal: theme.spacing.md,
          },
        ]}
      >
        <View style={styles.brandRow}>
          <View
            style={[
              styles.brandDot,
              { backgroundColor: theme.colors.primary },
            ]}
          />
          <Text style={[styles.brandTitle, { color: theme.colors.text }]}>
            CLOCKD
          </Text>
        </View>

        <View style={styles.headerActions}>
          <StreakBadge days={streakDays} />
          <Pressable
            onPress={toggleMode}
            accessibilityLabel="Switch light or dark mode"
            style={({ pressed }) => [
              styles.themeToggle,
              {
                backgroundColor: theme.colors.surface,
                borderColor: theme.colors.border,
                opacity: pressed ? 0.8 : 1,
              },
            ]}
          >
            <Ionicons
              name={mode === 'dark' ? 'sunny-outline' : 'moon-outline'}
              size={18}
              color={theme.colors.text}
            />
          </Pressable>
        </View>
      </View>

      {/* Main Content */}
      <View style={styles.body}>
        {screen === 'feed' && (
          <FeedScreen
            posts={posts}
            hasCheckedInToday={hasCheckedInToday}
            onSimulateGymArrival={() => setShowEntryMoment(true)}
            onOpenCamera={() => setScreen('camera')}
          />
        )}
        {screen === 'camera' && (
          <CameraScreen onCompleteCheckIn={handleCompleteCheckIn} />
        )}
        {screen === 'profile' && (
          <ProfileScreen
            streakDays={streakDays}
            weeklyHours={weeklyHours}
            pastCheckIns={pastCheckIns}
          />
        )}
      </View>

      {/* Bottom Tab Dock */}
      <View
        style={[
          styles.tabBar,
          {
            backgroundColor: theme.colors.surface,
            borderTopColor: theme.colors.border,
          },
        ]}
      >
        <TabButton
          label="Feed"
          icon="flame-outline"
          activeIcon="flame"
          active={screen === 'feed'}
          onPress={() => setScreen('feed')}
        />
        <TabButton
          label="Check In"
          icon="camera-outline"
          activeIcon="camera"
          active={screen === 'camera'}
          isCenterAction
          onPress={() => setScreen('camera')}
        />
        <TabButton
          label="Profile"
          icon="person-outline"
          activeIcon="person"
          active={screen === 'profile'}
          onPress={() => setScreen('profile')}
        />
      </View>

      {/* Full-Screen Entry Moment Overlay */}
      <EntryMomentOverlay
        visible={showEntryMoment}
        onContinue={handleEntryContinue}
      />
    </SafeAreaView>
  );
};

interface TabButtonProps {
  label: string;
  icon: keyof typeof Ionicons.glyphMap;
  activeIcon: keyof typeof Ionicons.glyphMap;
  active: boolean;
  isCenterAction?: boolean;
  onPress: () => void;
}

const TabButton: React.FC<TabButtonProps> = ({
  label,
  icon,
  activeIcon,
  active,
  isCenterAction = false,
  onPress,
}) => {
  const { theme } = useClockdTheme();

  if (isCenterAction) {
    return (
      <Pressable
        onPress={onPress}
        accessibilityRole="button"
        accessibilityLabel={label}
        style={({ pressed }) => [
          styles.centerTab,
          {
            backgroundColor: pressed
              ? theme.colors.primaryPressed
              : theme.colors.primary,
            borderRadius: theme.radii.pill,
            transform: [{ scale: pressed ? 0.96 : 1 }],
          },
        ]}
      >
        <Ionicons
          name={active ? activeIcon : icon}
          size={20}
          color={theme.colors.textOnOrange}
        />
        <Text
          style={[
            styles.centerTabLabel,
            { color: theme.colors.textOnOrange },
          ]}
        >
          {label}
        </Text>
      </Pressable>
    );
  }

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={label}
      style={({ pressed }) => [
        styles.tabBtn,
        { opacity: pressed ? 0.75 : 1 },
      ]}
    >
      <Ionicons
        name={active ? activeIcon : icon}
        size={22}
        color={active ? theme.colors.text : theme.colors.textMuted}
      />
      <Text
        style={[
          styles.tabLabel,
          {
            color: active ? theme.colors.text : theme.colors.textMuted,
          },
        ]}
      >
        {label}
      </Text>
    </Pressable>
  );
};

export default function App() {
  return (
    <SafeAreaProvider>
      <ThemeProvider>
        <ClockdShell />
      </ThemeProvider>
    </SafeAreaProvider>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
  },
  header: {
    height: 58,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    borderBottomWidth: 1,
  },
  brandRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  brandDot: {
    width: 10,
    height: 10,
    borderRadius: 5,
  },
  brandTitle: {
    fontSize: 20,
    fontWeight: '900',
    letterSpacing: 3,
  },
  headerActions: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
  },
  themeToggle: {
    width: 40,
    height: 40,
    borderRadius: 20,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  body: {
    flex: 1,
  },
  tabBar: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-around',
    paddingVertical: 10,
    paddingHorizontal: 14,
    borderTopWidth: 1,
  },
  tabBtn: {
    minWidth: 76,
    minHeight: 48,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 3,
  },
  tabLabel: {
    fontSize: 12,
    fontWeight: '700',
  },
  centerTab: {
    minHeight: 48,
    paddingHorizontal: 20,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
  },
  centerTabLabel: {
    fontSize: 14,
    fontWeight: '800',
  },
});
