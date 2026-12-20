import { Ionicons } from '@expo/vector-icons';
import React, { useEffect, useRef, useState } from 'react';
import {
  Animated,
  Pressable,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import { Card } from '../components/Card';
import { Chip } from '../components/Chip';
import { MOCK_TRACKS, MOTIVATIONAL_LINES } from '../data/mockData';
import { useClockdTheme } from '../theme/ThemeContext';

interface ActiveWorkoutScreenProps {
  startedAt: number;
  onUnlockAndFinish: (elapsedMinutes: number) => void;
}

function formatTimer(totalSeconds: number): string {
  const safe = Math.max(0, totalSeconds);
  const h = Math.floor(safe / 3600);
  const m = Math.floor((safe % 3600) / 60);
  const s = safe % 60;
  return [h, m, s].map((n) => String(n).padStart(2, '0')).join(':');
}

export const ActiveWorkoutScreen: React.FC<ActiveWorkoutScreenProps> = ({
  startedAt,
  onUnlockAndFinish,
}) => {
  const { theme } = useClockdTheme();
  const [elapsedSec, setElapsedSec] = useState(() =>
    Math.max(0, Math.floor((Date.now() - startedAt) / 1000))
  );
  const [isPlaying, setIsPlaying] = useState(true);
  const [lineIndex, setLineIndex] = useState(0);
  const fade = useRef(new Animated.Value(1)).current;

  const currentTrack = MOCK_TRACKS[0];

  useEffect(() => {
    const id = setInterval(() => {
      setElapsedSec(Math.max(0, Math.floor((Date.now() - startedAt) / 1000)));
    }, 1000);
    return () => clearInterval(id);
  }, [startedAt]);

  useEffect(() => {
    const rot = setInterval(() => {
      Animated.timing(fade, {
        toValue: 0,
        duration: 180,
        useNativeDriver: true,
      }).start(() => {
        setLineIndex((i) => (i + 1) % MOTIVATIONAL_LINES.length);
        Animated.timing(fade, {
          toValue: 1,
          duration: 220,
          useNativeDriver: true,
        }).start();
      });
    }, 5000);
    return () => clearInterval(rot);
  }, [fade]);

  return (
    <View
      style={[
        styles.container,
        {
          backgroundColor: theme.colors.background,
          paddingHorizontal: theme.spacing.lg,
        },
      ]}
    >
      {/* 1. Status Chip (tap to finish & unlock) */}
      <Chip
        label="Phone locked: music only"
        tone="softOrange"
        onPress={() => onUnlockAndFinish(Math.max(1, Math.round(elapsedSec / 60)))}
        icon={
          <Ionicons
            name="lock-closed"
            size={14}
            color={theme.colors.textOnSoftOrange}
          />
        }
        style={styles.centerChip}
      />

      {/* 2. Large Timer */}
      <Text
        style={[
          styles.timer,
          {
            color: theme.colors.text,
            fontSize: theme.typography.display,
          },
        ]}
      >
        {formatTimer(elapsedSec)}
      </Text>

      {/* 3. Now-Playing Card (Song Title, Artist, Play/Pause) */}
      <Card style={styles.musicCard}>
        <View style={styles.musicRow}>
          <View
            style={[
              styles.albumThumb,
              {
                backgroundColor: theme.colors.primary,
                borderRadius: theme.radii.md,
              },
            ]}
          >
            <Ionicons
              name="musical-notes"
              size={22}
              color={theme.colors.textOnOrange}
            />
          </View>

          <View style={styles.trackMeta}>
            <Text
              style={[
                styles.trackTitle,
                { color: theme.colors.text, fontSize: theme.typography.body },
              ]}
              numberOfLines={1}
            >
              {currentTrack.title}
            </Text>
            <Text
              style={[
                styles.trackArtist,
                { color: theme.colors.textMuted, fontSize: theme.typography.caption },
              ]}
              numberOfLines={1}
            >
              {currentTrack.artist}
            </Text>
          </View>

          <Pressable
            onPress={() => setIsPlaying((p) => !p)}
            accessibilityLabel={isPlaying ? 'Pause music' : 'Play music'}
            style={({ pressed }) => [
              styles.playButton,
              {
                backgroundColor: pressed
                  ? theme.colors.primaryPressed
                  : theme.colors.primary,
              },
            ]}
          >
            <Ionicons
              name={isPlaying ? 'pause' : 'play'}
              size={22}
              color={theme.colors.textOnOrange}
            />
          </Pressable>
        </View>
      </Card>

      {/* 4. One Rotating Motivational Line */}
      <Animated.Text
        style={[
          styles.quote,
          {
            color: theme.colors.textMuted,
            fontSize: theme.typography.h2,
            opacity: fade,
          },
        ]}
      >
        {MOTIVATIONAL_LINES[lineIndex]}
      </Animated.Text>
    </View>
  );
};

const styles = StyleSheet.create({
  container: {
    flex: 1,
    justifyContent: 'center',
    alignItems: 'center',
    gap: 36,
  },
  centerChip: {
    alignSelf: 'center',
  },
  timer: {
    fontWeight: '800',
    fontVariant: ['tabular-nums'],
    letterSpacing: -1,
  },
  musicCard: {
    width: '100%',
  },
  musicRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 14,
  },
  albumThumb: {
    width: 48,
    height: 48,
    alignItems: 'center',
    justifyContent: 'center',
  },
  trackMeta: {
    flex: 1,
  },
  trackTitle: {
    fontWeight: '700',
  },
  trackArtist: {
    marginTop: 2,
    fontWeight: '500',
  },
  playButton: {
    width: 50,
    height: 50,
    borderRadius: 25,
    alignItems: 'center',
    justifyContent: 'center',
  },
  quote: {
    fontWeight: '700',
    textAlign: 'center',
  },
});
