import React, { useEffect, useRef, useState } from 'react';
import {
  Camera,
  Check,
  LayoutGrid,
  Music,
  RefreshCw,
  Upload,
  Video,
  VideoOff,
} from 'lucide-react';
import { SessionStatus, Track } from '../types/clockd';
import { formatStopwatch } from '../utils/format';
import {
  captureVideoFrameToDataUrl,
  compressImageFileToDataUrl,
  createGymSceneDataUrl,
} from '../utils/photoAssets';
import { GlassPill } from './GlassPill';

interface ProofCameraCardProps {
  status: SessionStatus;
  elapsedSec: number;
  gymName: string;
  blockedCount: number;
  currentTrack: Track;
  capturedPhoto: string | null;
  onCapturePhoto: (dataUrl: string) => void;
  onOpenShield: () => void;
  onRequireClockIn: () => void;
}

const SAMPLE_SCENES: Array<{ key: string; label: string }> = [
  { key: 'mirror', label: 'FLOOR CHECK' },
  { key: 'barbell', label: 'POWER RACK' },
  { key: 'plates', label: 'PLATFORM' },
];

export const ProofCameraCard: React.FC<ProofCameraCardProps> = ({
  status,
  elapsedSec,
  gymName,
  blockedCount,
  currentTrack,
  capturedPhoto,
  onCapturePhoto,
  onOpenShield,
  onRequireClockIn,
}) => {
  const [sceneIdx, setSceneIdx] = useState(0);
  const [liveCamActive, setLiveCamActive] = useState(false);
  const [camError, setCamError] = useState<string | null>(null);
  const [flash, setFlash] = useState(false);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const isActive = status === 'active';

  const stopStream = () => {
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
    setLiveCamActive(false);
  };

  useEffect(() => {
    return () => {
      if (streamRef.current) {
        streamRef.current.getTracks().forEach((t) => t.stop());
      }
    };
  }, []);

  // Stop live stream once the single session photo is locked in
  useEffect(() => {
    if (capturedPhoto && liveCamActive) {
      stopStream();
    }
  }, [capturedPhoto, liveCamActive]);

  const toggleLiveCamera = async () => {
    setCamError(null);
    if (liveCamActive) {
      stopStream();
      return;
    }
    if (!navigator.mediaDevices?.getUserMedia) {
      setCamError('Camera preview unavailable — use Upload or Sample Snap.');
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment' },
        audio: false,
      });
      streamRef.current = stream;
      setLiveCamActive(true);
      requestAnimationFrame(() => {
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
        }
      });
    } catch {
      setCamError('Camera permission denied — tap Upload or Shutter for sample snap.');
    }
  };

  const triggerFlash = () => {
    setFlash(true);
    window.setTimeout(() => setFlash(false), 380);
  };

  const handleShutter = () => {
    if (!isActive) {
      onRequireClockIn();
      return;
    }
    if (capturedPhoto) {
      // Single-photo rule: already captured; allow opening file picker if they want to swap from camera
      fileInputRef.current?.click();
      return;
    }

    if (liveCamActive && videoRef.current) {
      const dataUrl = captureVideoFrameToDataUrl(videoRef.current);
      if (dataUrl) {
        triggerFlash();
        onCapturePhoto(dataUrl);
        stopStream();
        return;
      }
    }

    // Fallback to realistic atmospheric gym scene snap
    const scene = SAMPLE_SCENES[sceneIdx % SAMPLE_SCENES.length];
    const snap = createGymSceneDataUrl(scene.key, `${gymName.toUpperCase()} • PROOF`);
    triggerFlash();
    onCapturePhoto(snap);
  };

  const handleFileChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    try {
      const compressed = await compressImageFileToDataUrl(file);
      if (!isActive) {
        onRequireClockIn();
      }
      triggerFlash();
      onCapturePhoto(compressed);
    } catch {
      setCamError('Could not load that image.');
    }
  };

  const currentScene = SAMPLE_SCENES[sceneIdx % SAMPLE_SCENES.length];
  const previewSrc =
    capturedPhoto ??
    createGymSceneDataUrl(currentScene.key, `${gymName.toUpperCase()} • ${currentScene.label}`);

  return (
    <div className="flex flex-col gap-2.5">
      {/* Hidden native camera/file input */}
      <input
        ref={fileInputRef}
        type="file"
        accept="image/*"
        capture="environment"
        onChange={handleFileChange}
        className="hidden"
      />

      {/* Vertical BeReal-style Photo Frame */}
      <div
        className={`relative rounded-[28px] overflow-hidden border transition-all duration-500 aspect-[4/4.35] bg-[#121214] ${
          isActive ? 'border-white/15 shadow-[0_18px_50px_rgba(0,0,0,0.65)]' : 'border-white/8'
        }`}
      >
        {/* Background: Live Webcam OR Captured Photo OR Simulated Viewfinder */}
        {liveCamActive && !capturedPhoto ? (
          <video
            ref={videoRef}
            autoPlay
            playsInline
            muted
            className="w-full h-full object-cover"
          />
        ) : (
          <img
            src={previewSrc}
            alt="Proof of Lift frame"
            className={`w-full h-full object-cover transition-all duration-500 ${
              !isActive && !capturedPhoto ? 'opacity-55 grayscale-[30%]' : 'opacity-95'
            }`}
          />
        )}

        {/* Top & Bottom subtle vignette */}
        <div
          aria-hidden="true"
          className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/70 via-transparent to-black/80"
        />

        {/* Shutter Flash */}
        {flash && (
          <div
            aria-hidden="true"
            className="pointer-events-none absolute inset-0 bg-white animate-shutter-flash z-30"
          />
        )}

        {/* Large Session Timer overlaid at top center */}
        <div className="absolute top-4 inset-x-0 flex flex-col items-center z-10 pointer-events-none select-none">
          <span
            className={`text-[44px] leading-none font-light tracking-tight font-mono-tabular drop-shadow-[0_4px_18px_rgba(0,0,0,0.85)] ${
              isActive ? 'text-[#F5F5F5]' : 'text-zinc-400'
            }`}
          >
            {formatStopwatch(elapsedSec)}
          </span>
          <span className="mt-1 text-[10px] font-mono-tabular uppercase tracking-[0.22em] text-zinc-300/80">
            {capturedPhoto
              ? 'PROOF OF LIFT LOCKED • 1/1'
              : isActive
                ? 'SNAP 1 PHOTO TO LOG PROOF'
                : 'STANDBY • ENTER GYM TO CLOCK IN'}
          </span>
        </div>

        {/* Floating Glass Pill — Top Left (Apps Blocked) */}
        <div className="absolute top-[74px] left-3 z-20 max-w-[205px]">
          <GlassPill
            icon={<LayoutGrid className="w-3.5 h-3.5 stroke-[2.2]" />}
            title={isActive ? `${blockedCount} Apps blocked` : 'App Shield ready'}
            subtitle={isActive ? 'notifications off' : 'tap to configure'}
            onClick={onOpenShield}
          />
        </div>

        {/* Floating Glass Pill — Lower Right (Music & Allowed) */}
        <div className="absolute bottom-14 right-3 z-20 max-w-[210px]">
          <GlassPill
            icon={<Music className="w-3.5 h-3.5 stroke-[2.2]" />}
            title={`Music: ${currentTrack.title}`}
            subtitle="Phone & Timer allowed"
          />
        </div>

        {/* Subtle 1.0x lens indicator / Proof Locked chip */}
        <div className="absolute bottom-3.5 inset-x-0 flex items-center justify-center z-20">
          {capturedPhoto ? (
            <div className="px-3 py-1 rounded-full bg-black/70 backdrop-blur-md border border-[#F2C94C]/40 flex items-center gap-1.5">
              <Check className="w-3 h-3 text-[#F2C94C]" />
              <span className="text-[10px] font-mono-tabular tracking-wider text-[#F2C94C] uppercase">
                1/1 Session Photo Locked
              </span>
            </div>
          ) : (
            <div className="px-2.5 py-0.5 rounded-full bg-black/65 backdrop-blur-md border border-white/10 text-[10px] font-mono-tabular text-zinc-300">
              1.0x
            </div>
          )}
        </div>
      </div>

      {camError && (
        <p className="text-[11px] text-amber-300/90 text-center px-2">{camError}</p>
      )}

      {/* Latent-style Minimalist Shutter Bar */}
      <div className="rounded-2xl bg-[#151517] border border-white/8 px-4 py-2.5 flex items-center justify-between">
        {/* Upload / Native Camera Input */}
        <button
          type="button"
          onClick={() => fileInputRef.current?.click()}
          title="Take or upload real photo"
          className="flex flex-col items-center gap-0.5 text-zinc-400 hover:text-[#F5F5F5] transition-colors cursor-pointer min-w-[54px]"
        >
          <div className="w-9 h-9 rounded-full bg-[#0B0B0C] border border-white/10 flex items-center justify-center">
            <Upload className="w-4 h-4" />
          </div>
          <span className="text-[9px] font-mono-tabular uppercase tracking-wider">
            Upload
          </span>
        </button>

        {/* Signature Warm Amber Shutter Button */}
        <button
          type="button"
          onClick={handleShutter}
          aria-label={capturedPhoto ? 'Replace proof photo' : 'Capture proof of lift'}
          className="group relative flex items-center justify-center cursor-pointer"
        >
          <div
            className={`w-14 h-14 rounded-full border-2 flex items-center justify-center transition-all ${
              isActive
                ? 'border-[#F2C94C]/60 group-hover:border-[#F2C94C] shadow-[0_0_24px_rgba(242,201,76,0.28)]'
                : 'border-white/20 group-hover:border-white/40'
            }`}
          >
            <div
              className={`w-10 h-10 rounded-xl flex items-center justify-center transition-transform group-active:scale-90 ${
                capturedPhoto
                  ? 'bg-[#151517] border border-[#F2C94C] text-[#F2C94C]'
                  : 'bg-[#F2C94C] text-[#0B0B0C]'
              }`}
            >
              {capturedPhoto ? (
                <Check className="w-4 h-4 stroke-[2.5]" />
              ) : (
                <Camera className="w-4 h-4 stroke-[2.2]" />
              )}
            </div>
          </div>
        </button>

        {/* Live Webcam OR Cycle Sample Viewfinder */}
        <div className="flex items-center gap-1.5 min-w-[54px] justify-end">
          {!capturedPhoto && (
            <button
              type="button"
              onClick={() => setSceneIdx((i) => (i + 1) % SAMPLE_SCENES.length)}
              title="Switch sample viewfinder angle"
              className="w-8 h-8 rounded-full bg-[#0B0B0C] border border-white/10 flex items-center justify-center text-zinc-400 hover:text-white transition-colors cursor-pointer"
            >
              <RefreshCw className="w-3.5 h-3.5" />
            </button>
          )}
          <button
            type="button"
            onClick={toggleLiveCamera}
            title={liveCamActive ? 'Stop live webcam' : 'Enable live webcam'}
            className={`w-9 h-9 rounded-full border flex items-center justify-center transition-colors cursor-pointer ${
              liveCamActive
                ? 'bg-[#F2C94C]/15 border-[#F2C94C]/50 text-[#F2C94C]'
                : 'bg-[#0B0B0C] border-white/10 text-zinc-400 hover:text-white'
            }`}
          >
            {liveCamActive ? <VideoOff className="w-4 h-4" /> : <Video className="w-4 h-4" />}
          </button>
        </div>
      </div>
    </div>
  );
};
