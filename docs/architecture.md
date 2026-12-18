# Architecture

## Stack
- **Mobile:** Expo (React Native + TypeScript), one codebase for iOS and Android.
- **Backend:** Supabase. See [schema.md](schema.md) and [supabase/README.md](../supabase/README.md). (`apps/api` was an earlier Node prototype.)

## The hard part: blocking apps
| Platform | API | Notes |
|---|---|---|
| iOS | FamilyControls, ManagedSettings, DeviceActivity (Screen Time API) | Needs the Family Controls entitlement, which you request from Apple. Runs as native Swift extensions. |
| Android | UsageStatsManager + overlay or AccessibilityService | Needs special permissions; Play Store policy review applies. |

Both need native code, so we'll use an Expo **development build**
(`npx expo run:ios` / `run:android`, or EAS Build) instead of Expo Go once
blocking work starts. Expo config plugins / native modules keep this inside the
same project.

## Gym detection (ideas)
- Geofence around a saved gym location (expo-location)
- Manual "start session" button (simplest, build this first)
- NFC tag or QR code at the gym
