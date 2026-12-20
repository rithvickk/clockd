import { Ionicons } from '@expo/vector-icons';
import React from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { useClockdTheme } from '../theme/ThemeContext';

interface StreakBadgeProps {
  days: number;
  size?: 'sm' | 'md';
}

export const StreakBadge: React.FC<StreakBadgeProps> = ({ days, size = 'sm' }) => {
  const { theme } = useClockdTheme();
  const isMd = size === 'md';

  return (
    <View
      style={[
        styles.badge,
        {
          backgroundColor: theme.colors.primarySoft,
          borderRadius: theme.radii.pill,
          paddingHorizontal: isMd ? 14 : 10,
          paddingVertical: isMd ? 7 : 5,
        },
      ]}
    >
      <Ionicons
        name="flame"
        size={isMd ? 16 : 13}
        color={theme.colors.textOnSoftOrange}
      />
      <Text
        style={[
          styles.label,
          {
            color: theme.colors.textOnSoftOrange,
            fontSize: isMd ? 14 : 12,
          },
        ]}
      >
        {days}d streak
      </Text>
    </View>
  );
};

const styles = StyleSheet.create({
  badge: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
  },
  label: {
    fontWeight: '800',
    fontVariant: ['tabular-nums'],
  },
});
