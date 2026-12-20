export type ThemeMode = 'dark' | 'light';

export const palette = {
  orangePrimary: '#FF6B1A',
  orangeDeep: '#E8590C',
  orangeSoft: '#FFB27A',
  darkBg: '#111111',
  darkSurface: '#1B1B1D',
  darkSurfaceAlt: '#242427',
  darkBorder: 'rgba(255, 255, 255, 0.10)',
  lightBg: '#FAF7F2',
  lightSurface: '#FFFFFF',
  lightSurfaceAlt: '#F2ECE3',
  lightBorder: 'rgba(17, 17, 17, 0.09)',
  white: '#FFFFFF',
  black: '#111111',
} as const;

export interface ClockdTheme {
  mode: ThemeMode;
  colors: {
    background: string;
    surface: string;
    surfaceAlt: string;
    border: string;
    text: string;
    textMuted: string;
    primary: string;
    primaryPressed: string;
    primarySoft: string;
    textOnOrange: string;
    textOnSoftOrange: string;
    cardShadow: string;
  };
  spacing: {
    xs: number;
    sm: number;
    md: number;
    lg: number;
    xl: number;
    xxl: number;
  };
  radii: {
    sm: number;
    md: number;
    lg: number;
    card: number;
    pill: number;
  };
  typography: {
    display: number;
    h1: number;
    h2: number;
    body: number;
    caption: number;
  };
}

const sharedSpacing = {
  xs: 4,
  sm: 8,
  md: 16,
  lg: 20,
  xl: 24,
  xxl: 32,
};

const sharedRadii = {
  sm: 10,
  md: 14,
  lg: 20,
  card: 22,
  pill: 999,
};

const sharedTypography = {
  display: 56,
  h1: 28,
  h2: 20,
  body: 16,
  caption: 13,
};

export const darkTheme: ClockdTheme = {
  mode: 'dark',
  colors: {
    background: palette.darkBg,
    surface: palette.darkSurface,
    surfaceAlt: palette.darkSurfaceAlt,
    border: palette.darkBorder,
    text: palette.white,
    textMuted: '#A8A8AE',
    primary: palette.orangePrimary,
    primaryPressed: palette.orangeDeep,
    primarySoft: palette.orangeSoft,
    textOnOrange: palette.white,
    textOnSoftOrange: palette.black,
    cardShadow: '#000000',
  },
  spacing: sharedSpacing,
  radii: sharedRadii,
  typography: sharedTypography,
};

export const lightTheme: ClockdTheme = {
  mode: 'light',
  colors: {
    background: palette.lightBg,
    surface: palette.lightSurface,
    surfaceAlt: palette.lightSurfaceAlt,
    border: palette.lightBorder,
    text: palette.black,
    textMuted: '#57534E',
    primary: palette.orangePrimary,
    primaryPressed: palette.orangeDeep,
    primarySoft: palette.orangeSoft,
    textOnOrange: palette.black,
    textOnSoftOrange: palette.black,
    cardShadow: '#111111',
  },
  spacing: sharedSpacing,
  radii: sharedRadii,
  typography: sharedTypography,
};

export function getTheme(mode: ThemeMode): ClockdTheme {
  return mode === 'dark' ? darkTheme : lightTheme;
}
