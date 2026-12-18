# Latent Gym

Keep your phone out of your workout. Latent Gym blocks distracting apps while
you're at the gym, so the time you spend there goes into training.

## Repo layout

```
latent-for-gym/
├── apps/
│   └── mobile/            # iOS + Android app (Expo, React Native, TypeScript)
│       ├── App.tsx        # entry component
│       ├── assets/        # icons, splash, images
│       └── src/
│           ├── screens/       # full-page views
│           ├── components/    # reusable UI pieces
│           ├── features/      # product logic, one folder per feature
│           │   ├── blocking/  #   app blocking / Screen Time integration
│           │   ├── sessions/  #   workout sessions, streaks, stats
│           │   └── gyms/      #   gym locations, geofencing / check-in
│           ├── services/      # API clients, storage, native bridges
│           ├── hooks/         # shared React hooks
│           ├── theme/         # colors, spacing, typography
│           ├── types/         # shared TypeScript types
│           └── utils/         # small helpers
└── docs/                  # product notes, architecture, decisions
```

`apps/api` is the backend (session tracking + timelapse): see [apps/api/README.md](apps/api/README.md).

## Getting started

Requirements: Node.js 20+ and the Expo Go app on your phone.

```bash
cd apps/mobile
npm install
npm start        # scan the QR code with Expo Go
```

Typecheck: `npx tsc --noEmit`

> App blocking uses native APIs (Apple's Screen Time / FamilyControls, Android's
> usage-access APIs) that Expo Go can't run. That part needs a development build:
> see [docs/architecture.md](docs/architecture.md).
