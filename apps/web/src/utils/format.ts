import { CompletedSession, LiftEntry } from '../types/clockd';

export function formatStopwatch(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const hrs = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  if (hrs > 0) {
    return `${hrs}:${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
  }
  return `0:${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

export function formatCompactDuration(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const hrs = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  if (hrs > 0) {
    return `${hrs}h ${mins}m`;
  }
  if (mins > 0) {
    return `${mins}m ${secs}s`;
  }
  return `${secs}s`;
}

export function formatMinutesAsHours(totalMinutes: number): string {
  const safe = Math.max(0, Math.round(totalMinutes));
  const hrs = Math.floor(safe / 60);
  const mins = safe % 60;
  if (hrs > 0) return `${hrs}h ${mins}m`;
  return `${mins}m`;
}

export function formatTrackTime(seconds: number): string {
  const safe = Math.max(0, Math.floor(seconds));
  const m = Math.floor(safe / 60);
  const s = safe % 60;
  return `${m}:${String(s).padStart(2, '0')}`;
}

export function formatSessionDate(timestamp: number): string {
  const d = new Date(timestamp);
  return d.toLocaleDateString('en-US', {
    weekday: 'short',
    month: 'short',
    day: 'numeric',
  });
}

export function formatSessionTime(timestamp: number): string {
  const d = new Date(timestamp);
  return d.toLocaleTimeString('en-US', {
    hour: 'numeric',
    minute: '2-digit',
  });
}

export function formatLiftLabel(lift: LiftEntry | null): string {
  if (!lift) return 'Conditioning / Unlogged';
  return `${lift.exercise} • ${lift.weight} ${lift.unit} × ${lift.reps}${lift.isPR ? ' (PR)' : ''}`;
}

export function pickBestLift(lifts: LiftEntry[]): LiftEntry | null {
  if (lifts.length === 0) return null;
  const prs = lifts.filter((l) => l.isPR);
  if (prs.length > 0) {
    return prs.reduce((best, curr) => (curr.weight >= best.weight ? curr : best), prs[0]);
  }
  return lifts.reduce((best, curr) => (curr.weight >= best.weight ? curr : best), lifts[0]);
}

export function downloadSessionCardPng(session: CompletedSession): void {
  const width = 1080;
  const height = 1350;
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  if (!ctx) return;

  const drawCardAndExport = (img: HTMLImageElement | null) => {
    ctx.fillStyle = '#0B0B0C';
    ctx.fillRect(0, 0, width, height);

    const pad = 64;
    ctx.fillStyle = '#151517';
    ctx.strokeStyle = 'rgba(255,255,255,0.1)';
    ctx.lineWidth = 2;
    roundRect(ctx, pad, pad, width - pad * 2, height - pad * 2, 38);
    ctx.fill();
    ctx.stroke();

    ctx.fillStyle = '#F2C94C';
    ctx.beginPath();
    ctx.arc(132, 142, 8, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = '#F5F5F5';
    ctx.font = '600 28px Inter, system-ui, sans-serif';
    ctx.fillText('CLOCKD', 158, 152);

    const streakText = `DAY ${session.streakDay} STREAK`;
    ctx.font = '600 20px "JetBrains Mono", monospace';
    const streakMetrics = ctx.measureText(streakText);
    const badgeW = streakMetrics.width + 44;
    ctx.fillStyle = 'rgba(242, 201, 76, 0.12)';
    ctx.strokeStyle = 'rgba(242, 201, 76, 0.38)';
    roundRect(ctx, width - 116 - badgeW, 118, badgeW, 46, 23);
    ctx.fill();
    ctx.stroke();
    ctx.fillStyle = '#F2C94C';
    ctx.fillText(streakText, width - 116 - badgeW + 22, 148);

    ctx.fillStyle = '#9CA3AF';
    ctx.font = '500 23px Inter, system-ui, sans-serif';
    ctx.fillText(
      `${formatSessionDate(session.endedAt).toUpperCase()}  •  ${session.gymName.toUpperCase()}`,
      124,
      222
    );

    let yOffset = 265;

    if (img) {
      const boxX = 124;
      const boxY = 260;
      const boxW = width - 248;
      const boxH = 440;
      ctx.save();
      roundRect(ctx, boxX, boxY, boxW, boxH, 28);
      ctx.clip();
      const imgAspect = img.width / Math.max(1, img.height);
      const boxAspect = boxW / boxH;
      let drawW = boxW;
      let drawH = boxH;
      let drawX = boxX;
      let drawY = boxY;
      if (imgAspect > boxAspect) {
        drawW = boxH * imgAspect;
        drawX = boxX - (drawW - boxW) / 2;
      } else {
        drawH = boxW / imgAspect;
        drawY = boxY - (drawH - boxH) / 2;
      }
      ctx.drawImage(img, drawX, drawY, drawW, drawH);

      const grad = ctx.createLinearGradient(0, boxY + boxH - 170, 0, boxY + boxH);
      grad.addColorStop(0, 'rgba(0,0,0,0)');
      grad.addColorStop(1, 'rgba(11,11,12,0.88)');
      ctx.fillStyle = grad;
      ctx.fillRect(boxX, boxY, boxW, boxH);
      ctx.restore();

      ctx.strokeStyle = 'rgba(255,255,255,0.12)';
      ctx.lineWidth = 2;
      roundRect(ctx, boxX, boxY, boxW, boxH, 28);
      ctx.stroke();

      ctx.fillStyle = '#F2C94C';
      ctx.font = '600 18px "JetBrains Mono", monospace';
      ctx.fillText('PROOF OF LIFT', boxX + 28, boxY + boxH - 32);

      yOffset = 785;
    } else {
      yOffset = 340;
    }

    ctx.fillStyle = '#9CA3AF';
    ctx.font = '500 20px "JetBrains Mono", monospace';
    ctx.fillText('TIME LOCKED IN', 124, yOffset);

    ctx.fillStyle = '#F5F5F5';
    ctx.font = img ? '600 92px "JetBrains Mono", monospace' : '600 124px "JetBrains Mono", monospace';
    ctx.fillText(formatStopwatch(session.durationSec), 120, yOffset + (img ? 94 : 122));

    const detailTop = yOffset + (img ? 150 : 210);
    ctx.strokeStyle = 'rgba(255,255,255,0.08)';
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(124, detailTop);
    ctx.lineTo(width - 124, detailTop);
    ctx.stroke();

    ctx.fillStyle = '#9CA3AF';
    ctx.font = '500 20px "JetBrains Mono", monospace';
    ctx.fillText('BEST LIFT', 124, detailTop + 58);

    ctx.fillStyle = '#F5F5F5';
    ctx.font = '600 36px Inter, system-ui, sans-serif';
    ctx.fillText(formatLiftLabel(session.bestLift), 124, detailTop + 108);

    ctx.fillStyle = '#9CA3AF';
    ctx.font = '500 20px "JetBrains Mono", monospace';
    ctx.fillText('SOUNDTRACK', 124, detailTop + 184);

    ctx.fillStyle = '#F5F5F5';
    ctx.font = '500 32px Inter, system-ui, sans-serif';
    ctx.fillText(`${session.pinnedTrack.title} — ${session.pinnedTrack.artist}`, 124, detailTop + 230);

    ctx.fillStyle = '#F2C94C';
    ctx.font = '500 20px "JetBrains Mono", monospace';
    ctx.fillText(`"${session.mantra}"`, 124, height - 122);

    const link = document.createElement('a');
    link.download = `clockd-day-${session.streakDay}.png`;
    link.href = canvas.toDataURL('image/png');
    link.click();
  };

  if (session.photoDataUrl) {
    const img = new Image();
    img.onload = () => drawCardAndExport(img);
    img.onerror = () => drawCardAndExport(null);
    img.src = session.photoDataUrl;
  } else {
    drawCardAndExport(null);
  }
}

function roundRect(
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  w: number,
  h: number,
  r: number
) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}
