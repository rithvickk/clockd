import { Ionicons } from '@expo/vector-icons';
import React from 'react';
import {
  Image,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import { Avatar } from '../components/Avatar';
import { Card } from '../components/Card';
import { StreakBadge } from '../components/StreakBadge';
import { useClockdTheme } from '../theme/ThemeContext';
import { DailyGymHours, PastCheckIn } from '../types/clockd';

interface ProfileScreenProps {
  streakDays: number;
  weeklyHours: DailyGymHours[];
  pastCheckIns: PastCheckIn[];
}

export const ProfileScreen: React.FC<ProfileScreenProps> = ({
  streakDays,
  weeklyHours,
  pastCheckIns,
}) => {
  const { theme, mode, toggleMode } = useClockdTheme();
  const totalHours = weeklyHours.reduce((sum, d) => sum + d.hours, 0);
  const maxHours = Math.max(...weeklyHours.map((d) => d.hours), 1);

  return (
    <ScrollView
      showsVerticalScrollIndicator={false}
      contentContainerStyle={[
        styles.content,
        {
          paddingHorizontal: theme.spacing.md,
          paddingBottom: theme.spacing.xxl,
          gap: theme.spacing.md,
        },
      ]}
    >
      {/* Profile Header + Theme Toggle */}
      <View style={styles.headerRow}>
        <View style={styles.identity}>
          <Avatar initials="YO" size={52} hasLiveRing />
          <View>
            <Text
              style={[
                styles.name,
                { color: theme.colors.text, fontSize: theme.typography.h1 },
              ]}
            >
              You
            </Text>
            <Text
              style={[
                styles.subtitle,
                { color: theme.colors.textMuted, fontSize: theme.typography.caption },
              ]}
            >
              Carmichael Gym • Daily Check-ins
            </Text>
          </View>
        </View>

        <Pressable
          onPress={toggleMode}
          accessibilityLabel="Toggle light and dark theme"
          style={({ pressed }) => [
            styles.themeBtn,
            {
              backgroundColor: theme.colors.surface,
              borderColor: theme.colors.border,
              borderRadius: theme.radii.pill,
              opacity: pressed ? 0.8 : 1,
            },
          ]}
        >
          <Ionicons
            name={mode === 'dark' ? 'sunny' : 'moon'}
            size={18}
            color={theme.colors.text}
          />
        </Pressable>
      </View>

      {/* Streak & Weekly Summary Card */}
      <Card accentBorder>
        <View style={styles.streakRow}>
          <View>
            <Text
              style={[
                styles.cardEyebrow,
                { color: theme.colors.textMuted, fontSize: theme.typography.caption },
              ]}
            >
              CURRENT STREAK
            </Text>
            <Text
              style={[
                styles.bigHours,
                { color: theme.colors.text, fontSize: theme.typography.h1 },
              ]}
            >
              {totalHours.toFixed(1)} hrs this week
            </Text>
          </View>
          <StreakBadge days={streakDays} size="md" />
        </View>

        {/* Simple Weekly Bar Chart */}
        <View style={styles.chartRow}>
          {weeklyHours.map((item) => {
            const barHeight = Math.max(8, Math.round((item.hours / maxHours) * 92));
            return (
              <View key={item.day} style={styles.barCol}>
                <Text
                  style={[
                    styles.barValue,
                    { color: theme.colors.textMuted },
                  ]}
                >
                  {item.hours > 0 ? `${item.hours}h` : '–'}
                </Text>
                <View style={styles.barTrack}>
                  <View
                    style={[
                      styles.barFill,
                      {
                        height: barHeight,
                        backgroundColor:
                          item.hours > 0
                            ? theme.colors.primary
                            : theme.colors.surfaceAlt,
                        borderRadius: theme.radii.sm,
                      },
                    ]}
                  />
                </View>
                <Text style={[styles.barDay, { color: theme.colors.textMuted }]}>
                  {item.day}
                </Text>
              </View>
            );
          })}
        </View>
      </Card>

      {/* Past Check-Ins Grid */}
      <View style={{ gap: theme.spacing.sm }}>
        <Text
          style={[
            styles.sectionTitle,
            { color: theme.colors.text, fontSize: theme.typography.h2 },
          ]}
        >
          Past Check-Ins
        </Text>

        <View style={styles.grid}>
          {pastCheckIns.map((item) => (
            <View
              key={item.id}
              style={[
                styles.gridTile,
                {
                  borderRadius: theme.radii.lg,
                  backgroundColor: theme.colors.surface,
                  borderColor: theme.colors.border,
                },
              ]}
            >
              <Image
                source={{ uri: item.photoUri }}
                style={styles.gridPhoto}
                resizeMode="cover"
              />
              <View style={styles.gridOverlay}>
                <Text style={styles.gridDate}>{item.dateLabel}</Text>
                <Text style={styles.gridDuration}>{item.durationLabel}</Text>
              </View>
            </View>
          ))}
        </View>
      </View>
    </ScrollView>
  );
};

const styles = StyleSheet.create({
  content: {
    paddingTop: 12,
  },
  headerRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
  },
  identity: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
  },
  name: {
    fontWeight: '800',
    letterSpacing: -0.4,
  },
  subtitle: {
    marginTop: 2,
    fontWeight: '500',
  },
  themeBtn: {
    width: 48,
    height: 48,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  streakRow: {
    flexDirection: 'row',
    alignItems: 'flex-start',
    justifyContent: 'space-between',
    gap: 12,
  },
  cardEyebrow: {
    fontWeight: '700',
    letterSpacing: 0.8,
  },
  bigHours: {
    fontWeight: '800',
    marginTop: 4,
    fontVariant: ['tabular-nums'],
  },
  chartRow: {
    flexDirection: 'row',
    alignItems: 'flex-end',
    justifyContent: 'space-between',
    marginTop: 20,
    gap: 8,
  },
  barCol: {
    flex: 1,
    alignItems: 'center',
    gap: 6,
  },
  barValue: {
    fontSize: 11,
    fontWeight: '600',
    fontVariant: ['tabular-nums'],
  },
  barTrack: {
    height: 96,
    width: '100%',
    justifyContent: 'flex-end',
    alignItems: 'center',
  },
  barFill: {
    width: '72%',
  },
  barDay: {
    fontSize: 12,
    fontWeight: '700',
  },
  sectionTitle: {
    fontWeight: '800',
    letterSpacing: -0.3,
  },
  grid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 10,
  },
  gridTile: {
    width: '48.4%',
    aspectRatio: 3 / 3.8,
    overflow: 'hidden',
    borderWidth: 1,
    position: 'relative',
  },
  gridPhoto: {
    width: '100%',
    height: '100%',
  },
  gridOverlay: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    padding: 10,
    backgroundColor: 'rgba(17, 17, 17, 0.72)',
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  gridDate: {
    color: '#FFFFFF',
    fontSize: 12,
    fontWeight: '700',
  },
  gridDuration: {
    color: '#FFB27A',
    fontSize: 12,
    fontWeight: '700',
    fontVariant: ['tabular-nums'],
  },
});
