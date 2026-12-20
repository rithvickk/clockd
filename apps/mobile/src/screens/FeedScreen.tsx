import { Ionicons } from '@expo/vector-icons';
import React from 'react';
import {
  FlatList,
  Image,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import { Avatar } from '../components/Avatar';
import { Button } from '../components/Button';
import { Card } from '../components/Card';
import { Chip } from '../components/Chip';
import { LivePulseDot } from '../components/LivePulseDot';
import { StreakBadge } from '../components/StreakBadge';
import { useClockdTheme } from '../theme/ThemeContext';
import { CheckInPost } from '../types/clockd';

interface FeedScreenProps {
  posts: CheckInPost[];
  hasCheckedInToday: boolean;
  onSimulateGymArrival: () => void;
  onOpenCamera: () => void;
}

export const FeedScreen: React.FC<FeedScreenProps> = ({
  posts,
  hasCheckedInToday,
  onSimulateGymArrival,
  onOpenCamera,
}) => {
  const { theme } = useClockdTheme();
  const liveCount = posts.filter((p) => p.isLive).length;

  return (
    <FlatList
      data={posts}
      keyExtractor={(item) => item.id}
      showsVerticalScrollIndicator={false}
      contentContainerStyle={[
        styles.listContent,
        {
          paddingHorizontal: theme.spacing.md,
          paddingBottom: theme.spacing.xxl,
          gap: theme.spacing.md,
        },
      ]}
      ListHeaderComponent={
        <View style={{ gap: theme.spacing.md, marginBottom: theme.spacing.xs }}>
          <View style={styles.bannerRow}>
            <View style={{ flex: 1 }}>
              <Text
                style={[
                  styles.heading,
                  { color: theme.colors.text, fontSize: theme.typography.h1 },
                ]}
              >
                Today at the gym
              </Text>
              <Text
                style={[
                  styles.subheading,
                  { color: theme.colors.textMuted, fontSize: theme.typography.caption },
                ]}
              >
                {liveCount} friends training right now
              </Text>
            </View>
            {hasCheckedInToday ? (
              <Chip
                label="Checked in"
                tone="softOrange"
                icon={
                  <Ionicons
                    name="checkmark-circle"
                    size={15}
                    color={theme.colors.textOnSoftOrange}
                  />
                }
              />
            ) : (
              <Chip
                label="1 daily snap"
                tone="orange"
                onPress={onOpenCamera}
                icon={
                  <Ionicons
                    name="camera"
                    size={14}
                    color={theme.colors.textOnOrange}
                  />
                }
              />
            )}
          </View>

          <Button
            title={hasCheckedInToday ? 'Start Another Session' : "I'm at the Gym — Clock In"}
            onPress={onSimulateGymArrival}
            icon={
              <Ionicons
                name="flash"
                size={18}
                color={theme.colors.textOnOrange}
              />
            }
          />
        </View>
      }
      renderItem={({ item }) => (
        <Card noPadding accentBorder={item.isLive}>
          {/* Live Strip or Card Header */}
          <View style={[styles.cardHeader, { padding: theme.spacing.md }]}>
            <View style={styles.userRow}>
              <Avatar
                initials={item.initials}
                backgroundColor={item.avatarColor}
                hasLiveRing={item.isLive}
              />
              <View style={styles.userMeta}>
                <View style={styles.nameLine}>
                  <Text
                    style={[
                      styles.userName,
                      { color: theme.colors.text, fontSize: theme.typography.body },
                    ]}
                    numberOfLines={1}
                  >
                    {item.userName}
                  </Text>
                  {item.isLive && <LivePulseDot label="Live" />}
                </View>
                <Text
                  style={[
                    styles.gymMeta,
                    { color: theme.colors.textMuted, fontSize: theme.typography.caption },
                  ]}
                  numberOfLines={1}
                >
                  {item.gymName} • {item.timeSpentLabel}
                </Text>
              </View>
            </View>

            <StreakBadge days={item.streakDays} />
          </View>

          {/* Check-in Photo */}
          <View style={styles.photoWrap}>
            <Image
              source={{ uri: item.photoUri }}
              style={styles.photo}
              resizeMode="cover"
            />
            {item.frontPipUri && (
              <View
                style={[
                  styles.pipWrap,
                  {
                    borderColor: theme.colors.primary,
                    borderRadius: theme.radii.md,
                  },
                ]}
              >
                <Image
                  source={{ uri: item.frontPipUri }}
                  style={styles.pipImage}
                  resizeMode="cover"
                />
              </View>
            )}
            <View
              style={[
                styles.timeTag,
                {
                  backgroundColor: 'rgba(17, 17, 17, 0.78)',
                  borderRadius: theme.radii.pill,
                },
              ]}
            >
              <Text style={styles.timeTagText}>{item.postedAtLabel}</Text>
            </View>
          </View>

          {/* Motivational Caption */}
          <View style={{ padding: theme.spacing.md }}>
            <Text
              style={[
                styles.caption,
                { color: theme.colors.text, fontSize: theme.typography.body },
              ]}
            >
              {item.caption}
            </Text>
          </View>
        </Card>
      )}
    />
  );
};

const styles = StyleSheet.create({
  listContent: {
    paddingTop: 12,
  },
  bannerRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    gap: 12,
  },
  heading: {
    fontWeight: '800',
    letterSpacing: -0.5,
  },
  subheading: {
    marginTop: 2,
    fontWeight: '500',
  },
  cardHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    gap: 10,
  },
  userRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    flex: 1,
  },
  userMeta: {
    flex: 1,
  },
  nameLine: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  userName: {
    fontWeight: '700',
  },
  gymMeta: {
    marginTop: 2,
    fontWeight: '500',
  },
  photoWrap: {
    position: 'relative',
    width: '100%',
    aspectRatio: 4 / 4.4,
    backgroundColor: '#1E1E20',
  },
  photo: {
    width: '100%',
    height: '100%',
  },
  pipWrap: {
    position: 'absolute',
    top: 12,
    left: 12,
    width: 88,
    height: 118,
    borderWidth: 2,
    overflow: 'hidden',
    backgroundColor: '#111111',
  },
  pipImage: {
    width: '100%',
    height: '100%',
  },
  timeTag: {
    position: 'absolute',
    bottom: 12,
    right: 12,
    paddingHorizontal: 10,
    paddingVertical: 5,
  },
  timeTagText: {
    color: '#FFFFFF',
    fontSize: 12,
    fontWeight: '700',
  },
  caption: {
    fontWeight: '500',
    lineHeight: 22,
  },
});
