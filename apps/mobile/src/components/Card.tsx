import React from 'react';
import { StyleProp, StyleSheet, View, ViewStyle } from 'react-native';
import { useClockdTheme } from '../theme/ThemeContext';

interface CardProps {
  children: React.ReactNode;
  style?: StyleProp<ViewStyle>;
  noPadding?: boolean;
  accentBorder?: boolean;
}

export const Card: React.FC<CardProps> = ({
  children,
  style,
  noPadding = false,
  accentBorder = false,
}) => {
  const { theme } = useClockdTheme();

  return (
    <View
      style={[
        styles.card,
        {
          backgroundColor: theme.colors.surface,
          borderRadius: theme.radii.card,
          borderColor: accentBorder ? theme.colors.primary : theme.colors.border,
          padding: noPadding ? 0 : theme.spacing.md,
          shadowColor: theme.colors.cardShadow,
        },
        style,
      ]}
    >
      {children}
    </View>
  );
};

const styles = StyleSheet.create({
  card: {
    borderWidth: 1,
    overflow: 'hidden',
    shadowOpacity: 0.14,
    shadowRadius: 12,
    shadowOffset: { width: 0, height: 6 },
    elevation: 3,
  },
});
