import React from 'react';
import { Pressable, StyleProp, StyleSheet, Text, View, ViewStyle } from 'react-native';
import { useClockdTheme } from '../theme/ThemeContext';

type ChipTone = 'neutral' | 'orange' | 'softOrange';

interface ChipProps {
  label: string;
  tone?: ChipTone;
  icon?: React.ReactNode;
  onPress?: () => void;
  style?: StyleProp<ViewStyle>;
}

export const Chip: React.FC<ChipProps> = ({
  label,
  tone = 'neutral',
  icon,
  onPress,
  style,
}) => {
  const { theme } = useClockdTheme();

  const backgroundColor =
    tone === 'orange'
      ? theme.colors.primary
      : tone === 'softOrange'
        ? theme.colors.primarySoft
        : theme.colors.surfaceAlt;

  const textColor =
    tone === 'orange'
      ? theme.colors.textOnOrange
      : tone === 'softOrange'
        ? theme.colors.textOnSoftOrange
        : theme.colors.text;

  const borderColor =
    tone === 'neutral' ? theme.colors.border : 'transparent';

  const content = (
    <View
      style={[
        styles.chip,
        {
          backgroundColor,
          borderColor,
          borderRadius: theme.radii.pill,
          paddingHorizontal: theme.spacing.md,
          paddingVertical: theme.spacing.sm,
        },
        style,
      ]}
    >
      {icon}
      <Text style={[styles.text, { color: textColor, fontSize: theme.typography.caption }]}>
        {label}
      </Text>
    </View>
  );

  if (onPress) {
    return (
      <Pressable
        onPress={onPress}
        accessibilityRole="button"
        style={({ pressed }) => ({ opacity: pressed ? 0.85 : 1 })}
      >
        {content}
      </Pressable>
    );
  }

  return content;
};

const styles = StyleSheet.create({
  chip: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    borderWidth: 1,
    alignSelf: 'flex-start',
  },
  text: {
    fontWeight: '700',
    letterSpacing: 0.2,
  },
});
