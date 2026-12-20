import { Ionicons } from '@expo/vector-icons';
import { CameraType, CameraView, useCameraPermissions } from 'expo-camera';
import React, { useRef, useState } from 'react';
import {
  Image,
  Platform,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { Button } from '../components/Button';
import { Chip } from '../components/Chip';
import { SAMPLE_CAPTURED_PHOTO } from '../data/mockData';
import { useClockdTheme } from '../theme/ThemeContext';

interface CameraScreenProps {
  onCompleteCheckIn: (payload: {
    photoUri: string;
    frontPipUri?: string;
    gymName: string;
    caption: string;
  }) => void;
}

export const CameraScreen: React.FC<CameraScreenProps> = ({ onCompleteCheckIn }) => {
  const { theme } = useClockdTheme();
  const [facing, setFacing] = useState<CameraType>('back');
  const [dualCapture, setDualCapture] = useState(true);
  const [permission, requestPermission] = useCameraPermissions();
  const cameraRef = useRef<CameraView | null>(null);

  const [capturedUri, setCapturedUri] = useState<string | null>(null);
  const [gymName, setGymName] = useState('Carmichael Gym');
  const [caption, setCaption] = useState('Locked in. Phone down.');

  const toggleFacing = () => {
    setFacing((prev) => (prev === 'back' ? 'front' : 'back'));
  };

  const handleShutter = async () => {
    if (Platform.OS !== 'web' && permission?.granted && cameraRef.current) {
      try {
        const photo = await cameraRef.current.takePictureAsync({ quality: 0.75 });
        if (photo?.uri) {
          setCapturedUri(photo.uri);
          return;
        }
      } catch {
        // Fallback to sample photo if device camera fails
      }
    }
    setCapturedUri(SAMPLE_CAPTURED_PHOTO);
  };

  const handlePostAndStart = () => {
    if (!capturedUri) return;
    onCompleteCheckIn({
      photoUri: capturedUri,
      frontPipUri: dualCapture
        ? 'https://images.unsplash.com/photo-1583454110551-21f2fa2afe61?auto=format&fit=crop&w=400&q=80'
        : undefined,
      gymName: gymName.trim() || 'My Gym',
      caption: caption.trim() || 'Showed up today.',
    });
    setCapturedUri(null);
  };

  return (
    <View
      style={[
        styles.container,
        {
          backgroundColor: theme.colors.background,
          paddingHorizontal: theme.spacing.md,
          paddingBottom: theme.spacing.lg,
          gap: theme.spacing.md,
        },
      ]}
    >
      {/* Small "Lock in" Banner at Top */}
      <View
        style={[
          styles.lockBanner,
          {
            backgroundColor: theme.colors.surface,
            borderColor: theme.colors.border,
            borderRadius: theme.radii.pill,
          },
        ]}
      >
        <View style={styles.lockLeft}>
          <Ionicons name="lock-closed" size={16} color={theme.colors.primary} />
          <Text style={[styles.lockBannerText, { color: theme.colors.text }]}>
            Lock in — one daily check-in snap
          </Text>
        </View>
        <Chip
          label={dualCapture ? 'Dual ON' : 'Single'}
          tone={dualCapture ? 'softOrange' : 'neutral'}
          onPress={() => setDualCapture((v) => !v)}
        />
      </View>

      {/* Camera / Preview Viewport */}
      <View
        style={[
          styles.viewfinder,
          {
            backgroundColor: theme.colors.surface,
            borderColor: theme.colors.border,
            borderRadius: theme.radii.card,
          },
        ]}
      >
        {capturedUri ? (
          <>
            <Image
              source={{ uri: capturedUri }}
              style={styles.fill}
              resizeMode="cover"
            />
            {dualCapture && (
              <View
                style={[
                  styles.pipPreview,
                  {
                    borderColor: theme.colors.primary,
                    borderRadius: theme.radii.md,
                  },
                ]}
              >
                <Image
                  source={{
                    uri: 'https://images.unsplash.com/photo-1583454110551-21f2fa2afe61?auto=format&fit=crop&w=400&q=80',
                  }}
                  style={styles.fill}
                  resizeMode="cover"
                />
              </View>
            )}
          </>
        ) : permission?.granted ? (
          <View style={styles.fill}>
            <CameraView ref={cameraRef} style={styles.fill} facing={facing} />
            {dualCapture && (
              <View
                style={[
                  styles.pipMock,
                  {
                    borderColor: theme.colors.primary,
                    borderRadius: theme.radii.md,
                  },
                ]}
              >
                <Ionicons name="person" size={22} color="#FFFFFF" />
                <Text style={styles.pipMockLabel}>
                  {facing === 'back' ? 'FRONT' : 'BACK'}
                </Text>
              </View>
            )}
          </View>
        ) : (
          <View style={styles.permissionBox}>
            <Ionicons
              name="camera-outline"
              size={48}
              color={theme.colors.primary}
            />
            <Text style={[styles.permTitle, { color: theme.colors.text }]}>
              Show today’s workout
            </Text>
            <Text style={[styles.permBody, { color: theme.colors.textMuted }]}>
              Enable camera access or tap the orange shutter below to preview with a sample gym check-in.
            </Text>
            {permission && !permission.granted && (
              <Button
                title="Allow Camera"
                variant="secondary"
                onPress={requestPermission}
              />
            )}
          </View>
        )}
      </View>

      {/* Capture Controls OR Post & Start Workout */}
      {capturedUri ? (
        <View style={{ gap: theme.spacing.sm }}>
          <TextInput
            value={gymName}
            onChangeText={setGymName}
            placeholder="Gym name"
            placeholderTextColor={theme.colors.textMuted}
            style={[
              styles.input,
              {
                backgroundColor: theme.colors.surface,
                borderColor: theme.colors.border,
                color: theme.colors.text,
                borderRadius: theme.radii.md,
              },
            ]}
          />
          <TextInput
            value={caption}
            onChangeText={setCaption}
            placeholder="Motivational caption"
            placeholderTextColor={theme.colors.textMuted}
            style={[
              styles.input,
              {
                backgroundColor: theme.colors.surface,
                borderColor: theme.colors.border,
                color: theme.colors.text,
                borderRadius: theme.radii.md,
              },
            ]}
          />
          <View style={styles.postRow}>
            <Button
              title="Retake"
              variant="secondary"
              onPress={() => setCapturedUri(null)}
              style={{ flex: 1 }}
            />
            <Button
              title="Post & Lock In"
              onPress={handlePostAndStart}
              style={{ flex: 1.6 }}
            />
          </View>
        </View>
      ) : (
        <View style={styles.shutterBar}>
          <Pressable
            onPress={toggleFacing}
            accessibilityLabel="Toggle front or back camera"
            style={({ pressed }) => [
              styles.sideButton,
              {
                backgroundColor: theme.colors.surface,
                borderColor: theme.colors.border,
                opacity: pressed ? 0.8 : 1,
              },
            ]}
          >
            <Ionicons
              name="camera-reverse-outline"
              size={24}
              color={theme.colors.text}
            />
          </Pressable>

          {/* Big Circular Orange Shutter Button */}
          <Pressable
            onPress={handleShutter}
            accessibilityLabel="Take check-in photo"
            style={({ pressed }) => [
              styles.shutterOuter,
              {
                borderColor: theme.colors.primarySoft,
                shadowColor: theme.colors.primary,
                transform: [{ scale: pressed ? 0.94 : 1 }],
              },
            ]}
          >
            {({ pressed }) => (
              <View
                style={[
                  styles.shutterInner,
                  {
                    backgroundColor: pressed
                      ? theme.colors.primaryPressed
                      : theme.colors.primary,
                  },
                ]}
              >
                <Ionicons
                  name="camera"
                  size={28}
                  color={theme.colors.textOnOrange}
                />
              </View>
            )}
          </Pressable>

          <View style={styles.sideSpacer}>
            <Text style={[styles.facingLabel, { color: theme.colors.textMuted }]}>
              {facing.toUpperCase()}
            </Text>
          </View>
        </View>
      )}
    </View>
  );
};

const styles = StyleSheet.create({
  container: {
    flex: 1,
    paddingTop: 8,
  },
  lockBanner: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingLeft: 14,
    paddingRight: 6,
    paddingVertical: 6,
    borderWidth: 1,
  },
  lockLeft: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  lockBannerText: {
    fontSize: 14,
    fontWeight: '700',
  },
  viewfinder: {
    flex: 1,
    borderWidth: 1,
    overflow: 'hidden',
    position: 'relative',
  },
  fill: {
    width: '100%',
    height: '100%',
  },
  pipPreview: {
    position: 'absolute',
    top: 14,
    left: 14,
    width: 96,
    height: 128,
    borderWidth: 2,
    overflow: 'hidden',
    backgroundColor: '#111111',
  },
  pipMock: {
    position: 'absolute',
    top: 14,
    left: 14,
    width: 82,
    height: 108,
    borderWidth: 2,
    backgroundColor: 'rgba(17,17,17,0.75)',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 4,
  },
  pipMockLabel: {
    color: '#FFFFFF',
    fontSize: 10,
    fontWeight: '800',
    letterSpacing: 1,
  },
  permissionBox: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
    padding: 28,
    gap: 12,
  },
  permTitle: {
    fontSize: 20,
    fontWeight: '800',
  },
  permBody: {
    fontSize: 14,
    textAlign: 'center',
    lineHeight: 20,
  },
  shutterBar: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 20,
    paddingVertical: 8,
  },
  sideButton: {
    width: 54,
    height: 54,
    borderRadius: 27,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  shutterOuter: {
    width: 84,
    height: 84,
    borderRadius: 42,
    borderWidth: 3,
    alignItems: 'center',
    justifyContent: 'center',
    shadowOpacity: 0.45,
    shadowRadius: 16,
    shadowOffset: { width: 0, height: 6 },
    elevation: 8,
  },
  shutterInner: {
    width: 70,
    height: 70,
    borderRadius: 35,
    alignItems: 'center',
    justifyContent: 'center',
  },
  sideSpacer: {
    width: 54,
    alignItems: 'center',
  },
  facingLabel: {
    fontSize: 12,
    fontWeight: '700',
    letterSpacing: 0.8,
  },
  input: {
    minHeight: 48,
    paddingHorizontal: 14,
    borderWidth: 1,
    fontSize: 15,
    fontWeight: '500',
  },
  postRow: {
    flexDirection: 'row',
    gap: 10,
    marginTop: 4,
  },
});
