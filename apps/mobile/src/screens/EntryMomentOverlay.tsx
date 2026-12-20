import { Ionicons } from '@expo/vector-icons';
import React, { useEffect, useRef } from 'react';
import {
  Animated,
  Easing,
  Pressable,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import { palette } from '../theme';

interface EntryMomentOverlayProps {
  visible: boolean;
  onContinue: () => void;
}

export const EntryMomentOverlay: React.FC<EntryMomentOverlayProps> = ({
  visible,
  onContinue,
}) => {
  const opacity = useRef(new Animated.Value(0)).current;
  const scale = useRef(new Animated.Value(0.95)).current;

  useEffect(() => {
    if (!visible) return;
    opacity.setValue(0);
    scale.setValue(0.95);

    Animated.parallel([
      Animated.timing(opacity, {
        toValue: 1,
        duration: 240,
        easing: Easing.out(Easing.cubic),
        useNativeDriver: true,
      }),
      Animated.timing(scale, {
        toValue: 1,
        duration: 260,
        easing: Easing.out(Easing.cubic),
        useNativeDriver: true,
      }),
    ]).start();

    const timer = setTimeout(() => {
      Animated.timing(opacity, {
        toValue: 0,
        duration: 220,
        useNativeDriver: true,
      }).start(() => onContinue());
    }, 1700);

    return () => clearTimeout(timer);
  }, [visible, opacity, scale, onContinue]);

  if (!visible) return null;

  return (
    <Animated.View style={[styles.overlay, { opacity }]}>
      <Pressable style={styles.pressArea} onPress={onContinue}>
        <Animated.View style={[styles.centerBlock, { transform: [{ scale }] }]}>
          <View style={styles.iconCircle}>
            <Ionicons name="flame" size={34} color={palette.white} />
          </View>
          <Text style={styles.headline}>
            You're in.{'\n'}Phone down.{'\n'}Lift up.
          </Text>
          <Text style={styles.tapHint}>Tap anywhere to snap your check-in</Text>
        </Animated.View>
      </Pressable>
    </Animated.View>
  );
};

const styles = StyleSheet.create({
  overlay: {
    position: 'absolute',
    top: 0,
    right: 0,
    bottom: 0,
    left: 0,
    zIndex: 100,
    backgroundColor: palette.orangePrimary,
  },
  pressArea: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
    padding: 32,
  },
  centerBlock: {
    alignItems: 'center',
    gap: 20,
  },
  iconCircle: {
    width: 72,
    height: 72,
    borderRadius: 36,
    backgroundColor: palette.orangeDeep,
    alignItems: 'center',
    justifyContent: 'center',
  },
  headline: {
    color: palette.white,
    fontSize: 40,
    lineHeight: 46,
    fontWeight: '900',
    textAlign: 'center',
    letterSpacing: -1,
  },
  tapHint: {
    color: palette.black,
    fontSize: 14,
    fontWeight: '700',
    marginTop: 8,
  },
});
