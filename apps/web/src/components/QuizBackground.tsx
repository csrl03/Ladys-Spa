import { useEffect, useRef } from 'react';

export interface QuizPulse {
  x: number;
  y: number;
  color: string;
  nonce: number;
}

interface QuizBackgroundProps {
  paletteIndex: number;
  pulse: QuizPulse | null;
}

type RGB = [number, number, number];

const PALETTES: string[][] = [
  ['#ff3ea5', '#9a6bff', '#3fe0ff', '#ffb86b'], // 0 magenta / violet / cyan
  ['#ff5fa2', '#ff9e7a', '#ffd36e', '#b07bff'], // 1 warm rose / gold
  ['#ff3ea5', '#d12a8f', '#5aa7ff', '#9a6bff'], // 2 berry / ice
  ['#37e0ff', '#39d9b2', '#ffd36e', '#ff8f6b'], // 3 lagoon / tropical
  ['#b78cff', '#ff7fbf', '#6ee7ff', '#ffe08a'], // 4 aurora
  ['#ffd36e', '#ff7a59', '#ff3ea5', '#9a6bff'], // 5 ember / glow
];

function hexToRgb(hex: string): RGB {
  const h = hex.replace('#', '');
  return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)];
}

interface Ripple {
  x: number;
  y: number;
  start: number;
  color: RGB;
}

interface Blob {
  x: number;
  y: number;
  r: number;
  w: number;
  color: RGB;
}

/**
 * Reactive RGB halftone field: dots grow and glow around drifting light blobs,
 * follow the pointer and ripple outward from each selected answer.
 */
export default function QuizBackground({ paletteIndex, pulse }: QuizBackgroundProps) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const targetPalette = useRef(paletteIndex);
  const currentPalette = useRef<RGB[]>(PALETTES[0].map(hexToRgb));
  const pointer = useRef({ x: 0, y: 0, active: false, strength: 0 });
  const ripples = useRef<Ripple[]>([]);
  const lastNonce = useRef(0);

  useEffect(() => {
    targetPalette.current = Math.abs(paletteIndex) % PALETTES.length;
  }, [paletteIndex]);

  useEffect(() => {
    if (!pulse || pulse.nonce === lastNonce.current) return;
    lastNonce.current = pulse.nonce;
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduced) return;
    ripples.current.push({
      x: pulse.x,
      y: pulse.y,
      start: performance.now(),
      color: hexToRgb(pulse.color),
    });
    if (ripples.current.length > 5) ripples.current.shift();
  }, [pulse]);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d', { alpha: false });
    if (!ctx) return;

    const TAU = Math.PI * 2;
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let raf = 0;
    let width = window.innerWidth;
    let height = window.innerHeight;
    let spacing = 15;
    let dpr = 1;
    let points: { x: number; y: number }[] = [];

    const resize = () => {
      width = window.innerWidth;
      height = window.innerHeight;
      dpr = Math.min(window.devicePixelRatio || 1, width < 700 ? 1.35 : 1.25);
      spacing = width < 560 ? 12 : width < 980 ? 13.5 : width < 1500 ? 15 : 16.5;
      canvas.width = Math.max(1, Math.floor(width * dpr));
      canvas.height = Math.max(1, Math.floor(height * dpr));
      canvas.style.width = `${width}px`;
      canvas.style.height = `${height}px`;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      points = [];
      const offsetX = (width % spacing) / 2;
      const offsetY = (height % spacing) / 2;
      for (let y = offsetY + spacing / 2; y < height; y += spacing) {
        for (let x = offsetX + spacing / 2; x < width; x += spacing) {
          points.push({ x, y });
        }
      }
      targetPalette.current = targetPalette.current; // no-op to keep closure clear
    };

    const onPointerMove = (event: PointerEvent) => {
      pointer.current.x = event.clientX;
      pointer.current.y = event.clientY;
      pointer.current.active = event.pointerType !== 'touch' || event.buttons > 0 || event.type === 'pointerdown';
      pointer.current.strength = 1;
    };
    const onPointerDown = (event: PointerEvent) => {
      pointer.current.x = event.clientX;
      pointer.current.y = event.clientY;
      pointer.current.active = true;
      pointer.current.strength = 1.15;
    };
    const onPointerLeave = () => {
      pointer.current.active = false;
    };

    const draw = (now: number) => {
      raf = requestAnimationFrame(draw);
      const time = reduced ? 0 : now;

      // Smooth palette cross-fade
      const target = PALETTES[targetPalette.current].map(hexToRgb);
      const cur = currentPalette.current;
      let changed = false;
      for (let i = 0; i < 4; i++) {
        for (let c = 0; c < 3; c++) {
          const diff = target[i][c] - cur[i][c];
          if (Math.abs(diff) > 0.4) {
            cur[i][c] += diff * 0.055;
            changed = true;
          }
        }
      }
      if (!changed) for (let i = 0; i < 4; i++) for (let c = 0; c < 3; c++) cur[i][c] = target[i][c];

      // Fade pointer influence slowly when idle
      pointer.current.strength += ((pointer.current.active ? 1 : 0) - pointer.current.strength) * 0.06;

      const t = time * 0.00017;
      const blobs: Blob[] = [
        {
          x: 0.17 + 0.11 * Math.sin(t * 1.25),
          y: 0.26 + 0.1 * Math.cos(t * 0.92),
          r: 0.33,
          w: 1.22,
          color: cur[0],
        },
        {
          x: 0.76 + 0.1 * Math.cos(t * 0.83 + 0.4),
          y: 0.3 + 0.12 * Math.sin(t * 1.18 + 0.2),
          r: 0.31,
          w: 1.15,
          color: cur[1],
        },
        {
          x: 0.55 + 0.16 * Math.sin(t * 0.63 + 1.4),
          y: 0.78 + 0.08 * Math.cos(t * 0.74 + 0.7),
          r: 0.36,
          w: 0.95,
          color: cur[2],
        },
        {
          x: 0.9 + 0.06 * Math.sin(t * 0.9 + 0.8),
          y: 0.86 + 0.05 * Math.cos(t * 1.05),
          r: 0.24,
          w: 0.62,
          color: cur[3],
        },
        {
          x: 0.08 + 0.05 * Math.cos(t * 1.1),
          y: 0.86 + 0.07 * Math.sin(t * 0.8 + 0.3),
          r: 0.26,
          w: 0.58,
          color: cur[1],
        },
      ];

      const activeRipples: { x: number; y: number; radius: number; sigma: number; decay: number; color: RGB }[] = [];
      for (const r of ripples.current) {
        const age = (now - r.start) / 1000;
        if (age > 2.8) continue;
        activeRipples.push({
          x: r.x,
          y: r.y,
          radius: 34 + age * 380,
          sigma: 46 + age * 26,
          decay: Math.exp(-age * 1.15),
          color: r.color,
        });
      }

      ctx.fillStyle = '#07040c';
      ctx.fillRect(0, 0, width, height);

      const w = width;
      const h = height;
      const minDim = Math.min(w, h);
      const px = pointer.current.x;
      const py = pointer.current.y;
      const pStrength = pointer.current.strength * 0.82;
      const pointerRadius = Math.max(120, minDim * 0.2);

      for (let i = 0; i < points.length; i++) {
        const p = points[i];
        let field = 0;
        let sumR = 0;
        let sumG = 0;
        let sumB = 0;

        for (let b = 0; b < blobs.length; b++) {
          const blob = blobs[b];
          const dx = p.x / w - blob.x;
          const dy = p.y / h - blob.y;
          const d2 = (dx * dx + dy * dy) / (blob.r * blob.r);
          if (d2 > 3.2) continue;
          const weight = Math.exp(-d2 * 1.9) * blob.w;
          field += weight;
          sumR += blob.color[0] * weight;
          sumG += blob.color[1] * weight;
          sumB += blob.color[2] * weight;
        }

        if (pStrength > 0.02) {
          const pdx = p.x - px;
          const pdy = p.y - py;
          const pd2 = (pdx * pdx + pdy * pdy) / (pointerRadius * pointerRadius);
          if (pd2 < 4.5) {
            const weight = Math.exp(-pd2 * 2.1) * pStrength;
            field += weight;
            sumR += 255 * weight;
            sumG += 225 * weight;
            sumB += 248 * weight;
          }
        }

        for (let r = 0; r < activeRipples.length; r++) {
          const rip = activeRipples[r];
          const dx = p.x - rip.x;
          const dy = p.y - rip.y;
          const dist = Math.sqrt(dx * dx + dy * dy);
          const band = dist - rip.radius;
          if (band > rip.sigma * 2.6 || band < -rip.sigma * 2.6) continue;
          const weight = Math.exp(-(band * band) / (2 * rip.sigma * rip.sigma)) * rip.decay;
          if (weight < 0.008) continue;
          field += weight;
          sumR += rip.color[0] * weight;
          sumG += rip.color[1] * weight;
          sumB += rip.color[2] * weight;
        }

        const level = Math.min(1.12, field);
        if (level < 0.03) {
          ctx.fillStyle = 'rgba(165,135,180,0.07)';
          ctx.beginPath();
          ctx.arc(p.x, p.y, spacing * 0.05, 0, TAU);
          ctx.fill();
          continue;
        }

        const boost = Math.max(0, level - 0.9) * 0.45;
        let cr = sumR + 255 * boost * 0.55;
        let cg = sumG + 235 * boost * 0.5;
        let cb = sumB + 250 * boost * 0.55;
        if (cr > 255) cr = 255;
        if (cg > 255) cg = 255;
        if (cb > 255) cb = 255;

        const radius = Math.min(spacing * 0.43, spacing * (0.08 + 0.355 * Math.pow(level, 0.84)));
        const alpha = Math.min(0.95, 0.17 + level * 0.78);
        ctx.fillStyle = `rgba(${cr | 0},${cg | 0},${cb | 0},${alpha.toFixed(3)})`;
        ctx.beginPath();
        ctx.arc(p.x, p.y, radius, 0, TAU);
        ctx.fill();
      }
    };

    resize();
    raf = requestAnimationFrame(draw);
    window.addEventListener('resize', resize);
    window.addEventListener('pointermove', onPointerMove, { passive: true });
    window.addEventListener('pointerdown', onPointerDown, { passive: true });
    document.addEventListener('pointerleave', onPointerLeave);

    return () => {
      cancelAnimationFrame(raf);
      window.removeEventListener('resize', resize);
      window.removeEventListener('pointermove', onPointerMove);
      window.removeEventListener('pointerdown', onPointerDown);
      document.removeEventListener('pointerleave', onPointerLeave);
    };
  }, []);

  return <canvas ref={canvasRef} className="quiz-bg" aria-hidden="true" />;
}
