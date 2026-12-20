import React from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { useClockdTheme } from '../theme/ThemeContext';

interface AvatarProps {
  initials: string;
  size?: number;
  backgroundColor?: string;
  hasLiveRing?: boolean;
}

export const Avatar: React.FC<AvatarProps> = ({
  initials,
  size = 42,
  backgroundColor,
  hasLiveRing = false,
}) => {
  const { theme } = useClockdTheme();
  const bg = backgroundColor ?? theme.colors.primary;

  return (
    <View
      style={[
        styles.ring,
        {
          width: size + 6,
          height: size + 6,
          borderRadius: (size + 6) / 2,
          borderColor: hasLiveRing ? theme.colors.primary : 'transparent',
          borderWidth: hasLiveRing ? 2 : 0,
        },
      ]}
    >
      <View
        style={[
          styles.circle,
          {
            width: size,
            height: size,
            borderRadius: size / 2,
            backgroundColor: bg,
          },
        ]}
      >
        <Text
          style={[
            styles.initials,
            {
              fontSize: Math.round(size * 0.36),
              color: theme.colors.textOnOrange,
            },
          ]}
        >
          {initials}
        </Text>
      </View>
    </View>
  );
};

const styles = StyleSheet.create({
  ring: {
    alignItems: 'center',
    justifyContent: 'center',
  },
  circle: {
    alignItems: 'center',
    justifyContent: 'center',
  },
  initials: {
    fontWeight: '800',
  },
});
