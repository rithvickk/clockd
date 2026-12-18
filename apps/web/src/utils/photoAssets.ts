// Generates crisp, moody editorial dark-gym photography placeholders as lightweight SVG data URLs
// and provides client-side Canvas compression for user-captured Proof of Lift photos.

interface ScenePreset {
  id: string;
  title: string;
  subtitle: string;
  accent: string;
  bgTop: string;
  bgBottom: string;
  motif: 'barbell' | 'mirror' | 'plates' | 'rack' | 'kettlebell' | 'stairs';
}

const SCENE_PRESETS: Record<string, ScenePreset> = {
  barbell: {
    id: 'barbell',
    title: 'POWER RACK 04',
    subtitle: '225 LBS • CHALK & IRON',
    accent: '#F2C94C',
    bgTop: '#1A1712',
    bgBottom: '#09090B',
    motif: 'barbell',
  },
  mirror: {
    id: 'mirror',
    title: 'CARMICHAEL FLOOR',
    subtitle: 'LOCKED IN • POST-SET',
    accent: '#E5B83B',
    bgTop: '#18181B',
    bgBottom: '#09090B',
    motif: 'mirror',
  },
  plates: {
    id: 'plates',
    title: 'DEADLIFT PLATFORM',
    subtitle: '405 LBS • NO STRAPS',
    accent: '#F2C94C',
    bgTop: '#191610',
    bgBottom: '#0A0A0C',
    motif: 'plates',
  },
  rack: {
    id: 'rack',
    title: 'DUMBBELL BAY',
    subtitle: '6:14 AM • ZERO NOISE',
    accent: '#D4A838',
    bgTop: '#17171B',
    bgBottom: '#09090B',
    motif: 'rack',
  },
  kettlebell: {
    id: 'kettlebell',
    title: 'TURF CONDITIONING',
    subtitle: 'EMOM • ZONE 4',
    accent: '#F2C94C',
    bgTop: '#1B1914',
    bgBottom: '#09090B',
    motif: 'kettlebell',
  },
  stairs: {
    id: 'stairs',
    title: 'CARDIO DECK',
    subtitle: '45 MIN • STEADY OUTPUT',
    accent: '#E5B83B',
    bgTop: '#16161A',
    bgBottom: '#08080A',
    motif: 'stairs',
  },
};

function renderMotifSvg(motif: ScenePreset['motif'], accent: string): string {
  switch (motif) {
    case 'barbell':
      return `
        <line x1="55" y1="240" x2="345" y2="240" stroke="#71717A" stroke-width="5" stroke-linecap="round"/>
        <rect x="78" y="175" width="16" height="130" rx="4" fill="#27272A" stroke="#52525B" stroke-width="2"/>
        <rect x="98" y="190" width="14" height="100" rx="3" fill="#3F3F46" stroke="${accent}" stroke-opacity="0.45" stroke-width="1.5"/>
        <rect x="306" y="175" width="16" height="130" rx="4" fill="#27272A" stroke="#52525B" stroke-width="2"/>
        <rect x="288" y="190" width="14" height="100" rx="3" fill="#3F3F46" stroke="${accent}" stroke-opacity="0.45" stroke-width="1.5"/>
        <circle cx="200" cy="140" r="68" fill="${accent}" fill-opacity="0.06"/>
      `;
    case 'plates':
      return `
        <circle cx="200" cy="240" r="88" fill="#18181B" stroke="#3F3F46" stroke-width="3"/>
        <circle cx="200" cy="240" r="62" fill="none" stroke="${accent}" stroke-opacity="0.4" stroke-width="2" stroke-dasharray="10 6"/>
        <circle cx="200" cy="240" r="22" fill="#09090B" stroke="#71717A" stroke-width="3"/>
        <text x="200" y="180" text-anchor="middle" fill="#A1A1AA" font-family="monospace" font-size="13" letter-spacing="3">45 LB</text>
      `;
    case 'rack':
      return `
        <line x1="70" y1="205" x2="330" y2="205" stroke="#3F3F46" stroke-width="4" stroke-linecap="round"/>
        <line x1="70" y1="275" x2="330" y2="275" stroke="#27272A" stroke-width="4" stroke-linecap="round"/>
        <rect x="95" y="182" width="38" height="46" rx="8" fill="#27272A" stroke="${accent}" stroke-opacity="0.35"/>
        <rect x="155" y="182" width="38" height="46" rx="8" fill="#27272A" stroke="#52525B"/>
        <rect x="215" y="182" width="38" height="46" rx="8" fill="#27272A" stroke="#52525B"/>
        <rect x="275" y="182" width="38" height="46" rx="8" fill="#27272A" stroke="${accent}" stroke-opacity="0.35"/>
      `;
    case 'kettlebell':
      return `
        <path d="M168 190 C168 148, 232 148, 232 190" fill="none" stroke="#71717A" stroke-width="11" stroke-linecap="round"/>
        <circle cx="200" cy="245" r="56" fill="#27272A" stroke="${accent}" stroke-opacity="0.45" stroke-width="2"/>
        <circle cx="200" cy="245" r="24" fill="${accent}" fill-opacity="0.1"/>
      `;
    case 'stairs':
      return `
        <path d="M85 300 L145 300 L145 262 L205 262 L205 224 L265 224 L265 186 L320 186" fill="none" stroke="${accent}" stroke-opacity="0.6" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
        <circle cx="265" cy="145" r="42" fill="${accent}" fill-opacity="0.07"/>
      `;
    case 'mirror':
    default:
      return `
        <rect x="115" y="120" width="170" height="230" rx="18" fill="#121215" stroke="#3F3F46" stroke-width="2"/>
        <circle cx="200" cy="205" r="28" fill="#27272A" stroke="${accent}" stroke-opacity="0.5" stroke-width="2"/>
        <path d="M150 305 C150 262, 250 262, 250 305" fill="#1F1F23" stroke="#52525B" stroke-width="2"/>
        <rect x="184" y="218" width="32" height="52" rx="6" fill="#09090B" stroke="${accent}" stroke-width="1.5"/>
        <circle cx="200" cy="233" r="4" fill="${accent}"/>
      `;
  }
}

export function createGymSceneDataUrl(
  presetKey: keyof typeof SCENE_PRESETS | string = 'barbell',
  customOverlay?: string
): string {
  const preset = SCENE_PRESETS[presetKey] ?? SCENE_PRESETS.barbell;
  const label = customOverlay ?? preset.title;
  const svg = `
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 500" width="400" height="500">
      <defs>
        <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="${preset.bgTop}"/>
          <stop offset="100%" stop-color="${preset.bgBottom}"/>
        </linearGradient>
        <radialGradient id="spot" cx="50%" cy="32%" r="55%">
          <stop offset="0%" stop-color="${preset.accent}" stop-opacity="0.16"/>
          <stop offset="100%" stop-color="${preset.accent}" stop-opacity="0"/>
        </radialGradient>
        <pattern id="grid" width="28" height="28" patternUnits="userSpaceOnUse">
          <path d="M 28 0 L 0 0 0 28" fill="none" stroke="rgba(255,255,255,0.03)" stroke-width="1"/>
        </pattern>
      </defs>
      <rect width="400" height="500" fill="url(#bg)"/>
      <rect width="400" height="500" fill="url(#grid)"/>
      <rect width="400" height="500" fill="url(#spot)"/>
      ${renderMotifSvg(preset.motif, preset.accent)}
      <text x="200" y="395" text-anchor="middle" fill="#F5F5F5" fill-opacity="0.88" font-family="Inter, system-ui, sans-serif" font-size="13" font-weight="600" letter-spacing="3">${escapeXml(label)}</text>
      <text x="200" y="418" text-anchor="middle" fill="#9CA3AF" fill-opacity="0.75" font-family="monospace" font-size="10" letter-spacing="2">${escapeXml(preset.subtitle)}</text>
    </svg>
  `.trim();
  return `data:image/svg+xml;utf8,${encodeURIComponent(svg)}`;
}

function escapeXml(text: string): string {
  return text
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

export function compressImageFileToDataUrl(file: File, maxDim = 760): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('Failed to read image file'));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error('Invalid image format'));
      img.onload = () => {
        const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
        const width = Math.max(1, Math.round(img.width * scale));
        const height = Math.max(1, Math.round(img.height * scale));
        const canvas = document.createElement('canvas');
        canvas.width = width;
        canvas.height = height;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          resolve(String(reader.result));
          return;
        }
        ctx.drawImage(img, 0, 0, width, height);
        resolve(canvas.toDataURL('image/jpeg', 0.74));
      };
      img.src = String(reader.result);
    };
    reader.readAsDataURL(file);
  });
}

export function captureVideoFrameToDataUrl(video: HTMLVideoElement, maxDim = 760): string | null {
  if (!video.videoWidth || !video.videoHeight) return null;
  const scale = Math.min(1, maxDim / Math.max(video.videoWidth, video.videoHeight));
  const width = Math.max(1, Math.round(video.videoWidth * scale));
  const height = Math.max(1, Math.round(video.videoHeight * scale));
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;
  ctx.drawImage(video, 0, 0, width, height);
  return canvas.toDataURL('image/jpeg', 0.76);
}
