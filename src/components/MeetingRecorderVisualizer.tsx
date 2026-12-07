import { useEffect, useRef } from 'react';
import type { VoiceTuneMetrics } from '../utils/meetingUtils';

export type VisualizerPhase =
  | 'idle'
  | 'recording'
  | 'paused'
  | 'uploading'
  | 'streaming'
  | 'done';

interface MeetingRecorderVisualizerProps {
  phase: VisualizerPhase;
  /** Mutable ref holding normalized live mic amplitude [0..1] for zero-re-render 60fps reactivity */
  audioLevelRef: React.MutableRefObject<number>;
  /** Mutable ref holding normalized 32-band vocal frequency bins [0..1] */
  frequencyBinsRef: React.MutableRefObject<Float32Array>;
  /** Optional mutable ref holding real-time voice tune features (pitch, bass/mid/treble, onset pulse) */
  voiceTuneRef?: React.MutableRefObject<VoiceTuneMetrics>;
  /** Pause continuous canvas animation (e.g. while a modal dialog is open) */
  frozen?: boolean;
  className?: string;
}

interface SpherePoint {
  x: number;
  y: number;
  z: number;
  lat: number;
  lon: number;
  seed: number;
}

interface RibbonConfig {
  /** Base tilt around X, Y, Z axes */
  tiltX: number;
  tiltY: number;
  tiltZ: number;
  /** Angular arc coverage in radians */
  arcSpan: number;
  /** Width of the filament curtain */
  curtainWidth: number;
  /** Orbital speed multiplier */
  speed: number;
  /** Radial base offset multiplier */
  radiusScale: number;
  /** Number of parallel dotted filaments */
  strands: number;
  /** Samples along each filament */
  samples: number;
  /** Wave frequency along arc */
  waveFreq: number;
  /** Secondary fold twist */
  foldTwist: number;
  /** Phase offset */
  phaseOffset: number;
  /** Color shift (0 = cyan-leading, 1 = magenta-leading) */
  hueShift: number;
}

interface SonicRipple {
  age: number;
  maxAge: number;
  pitch: number;
  strength: number;
}

const CORE_POINTS: SpherePoint[] = (() => {
  const count = 380;
  const points: SpherePoint[] = [];
  const goldenAngle = Math.PI * (3 - Math.sqrt(5));
  for (let i = 0; i < count; i += 1) {
    const y = 1 - (i / (count - 1)) * 2;
    const radiusAtY = Math.sqrt(Math.max(0, 1 - y * y));
    const theta = goldenAngle * i;
    const x = Math.cos(theta) * radiusAtY;
    const z = Math.sin(theta) * radiusAtY;
    points.push({
      x,
      y,
      z,
      lat: Math.asin(Math.max(-1, Math.min(1, y))),
      lon: theta % (Math.PI * 2),
      seed: (i * 0.61803398875) % 1,
    });
  }
  return points;
})();

const RIBBONS: RibbonConfig[] = [
  {
    tiltX: 0.52,
    tiltY: 0.25,
    tiltZ: -0.45,
    arcSpan: Math.PI * 1.42,
    curtainWidth: 0.64,
    speed: 0.62,
    radiusScale: 1.0,
    strands: 16,
    samples: 40,
    waveFreq: 2.4,
    foldTwist: 1.15,
    phaseOffset: 0.0,
    hueShift: 0.0,
  },
  {
    tiltX: -0.78,
    tiltY: 0.68,
    tiltZ: 0.56,
    arcSpan: Math.PI * 1.32,
    curtainWidth: 0.58,
    speed: -0.48,
    radiusScale: 0.94,
    strands: 14,
    samples: 36,
    waveFreq: 2.1,
    foldTwist: -1.05,
    phaseOffset: 2.15,
    hueShift: 0.55,
  },
  {
    tiltX: 1.15,
    tiltY: -0.42,
    tiltZ: 0.88,
    arcSpan: Math.PI * 1.15,
    curtainWidth: 0.44,
    speed: 0.36,
    radiusScale: 1.05,
    strands: 12,
    samples: 32,
    waveFreq: 1.8,
    foldTwist: 0.88,
    phaseOffset: 4.3,
    hueShift: 0.28,
  },
];

function rotate3D(
  x: number,
  y: number,
  z: number,
  rx: number,
  ry: number,
  rz: number,
): [number, number, number] {
  const cosX = Math.cos(rx);
  const sinX = Math.sin(rx);
  const y1 = y * cosX - z * sinX;
  const z1 = y * sinX + z * cosX;

  const cosY = Math.cos(ry);
  const sinY = Math.sin(ry);
  const x2 = x * cosY + z1 * sinY;
  const z2 = -x * sinY + z1 * cosY;

  const cosZ = Math.cos(rz);
  const sinZ = Math.sin(rz);
  const x3 = x2 * cosZ - y1 * sinZ;
  const y3 = x2 * sinZ + y1 * cosZ;

  return [x3, y3, z2];
}

/**
 * Palette cloned from the reference holographic voice sphere:
 * deep violet-indigo (#4f46e5) -> electric magenta-pink (#e838b5) -> luminous cyan (#22d3ee) -> incandescent highlight (#e0faff).
 */
function samplePalette(t: number, intensity: number): [number, number, number] {
  const wrapped = ((t % 1) + 1) % 1;
  let r = 0;
  let g = 0;
  let b = 0;

  if (wrapped < 0.36) {
    const k = wrapped / 0.36;
    // Deep violet -> Electric magenta
    r = 92 + (236 - 92) * k;
    g = 46 + (48 - 46) * k;
    b = 214 + (196 - 214) * k;
  } else if (wrapped < 0.72) {
    const k = (wrapped - 0.36) / 0.36;
    // Electric magenta -> Luminous cyan
    r = 236 + (34 - 236) * k;
    g = 48 + (218 - 48) * k;
    b = 196 + (242 - 196) * k;
  } else {
    const k = (wrapped - 0.72) / 0.28;
    // Luminous cyan -> Deep violet
    r = 34 + (92 - 34) * k;
    g = 218 + (46 - 218) * k;
    b = 242 + (214 - 242) * k;
  }

  // Push crest highlights toward incandescent white-cyan/pink
  const boost = Math.max(0, Math.min(1, intensity)) * 0.38;
  r = Math.min(255, r + (255 - r) * boost);
  g = Math.min(255, g + (255 - g) * boost);
  b = Math.min(255, b + (255 - b) * boost);

  return [Math.round(r), Math.round(g), Math.round(b)];
}

export function MeetingRecorderVisualizer({
  phase,
  audioLevelRef,
  frequencyBinsRef,
  voiceTuneRef,
  frozen = false,
  className = '',
}: MeetingRecorderVisualizerProps) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const phaseRef = useRef<VisualizerPhase>(phase);
  phaseRef.current = phase;
  const frozenRef = useRef<boolean>(frozen);
  frozenRef.current = frozen;

  // Interactive pointer tilt refs for subtle 3D parallax
  const targetTiltRef = useRef<{ x: number; y: number }>({ x: 0, y: 0 });

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d', { alpha: false });
    if (!ctx) return;

    const motionQuery =
      typeof window !== 'undefined' && typeof window.matchMedia === 'function'
        ? window.matchMedia('(prefers-reduced-motion: reduce)')
        : null;
    let reducedMotion = motionQuery?.matches ?? false;

    const handleMotionChange = (event: MediaQueryListEvent) => {
      reducedMotion = event.matches;
    };
    motionQuery?.addEventListener?.('change', handleMotionChange);

    let width = 320;
    let height = 320;
    let dpr = Math.min(window.devicePixelRatio || 1, 2);

    const resize = () => {
      const rect = canvas.getBoundingClientRect();
      width = Math.max(220, Math.round(rect.width || 320));
      height = Math.max(220, Math.round(rect.height || 320));
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      canvas.width = Math.round(width * dpr);
      canvas.height = Math.round(height * dpr);
    };

    resize();
    const resizeObserver =
      typeof ResizeObserver !== 'undefined'
        ? new ResizeObserver(() => {
            resize();
            if (reducedMotion || frozenRef.current) {
              renderFrame(simTime, 0.2, 0.12, 0.12, 0.1, 0.45);
            }
          })
        : null;
    resizeObserver?.observe(canvas);

    let rafId = 0;
    let lastTs = performance.now();
    let simTime = 1.4; // Start on an expressive sculptural ribbon angle
    let smoothedLevel = 0.08;
    let smoothedBass = 0.0;
    let smoothedMid = 0.0;
    let smoothedTreble = 0.0;
    let smoothedPitch = 0.45;
    let smoothedEnergy = 0.25;
    let smoothedTiltX = 0;
    let smoothedTiltY = 0;
    let rippleCooldown = 0;
    const ripples: SonicRipple[] = [];

    const renderFrame = (
      time: number,
      level: number,
      bass: number,
      mid: number,
      treble: number,
      pitch: number,
    ) => {
      const activePhase = phaseRef.current;
      const isRecording = activePhase === 'recording';
      const cx = width * 0.5;
      const cy = height * 0.455;
      const baseRadius = Math.min(width, height) * 0.34;
      const scaleFactor = Math.max(0.85, Math.min(1.65, baseRadius / 145));
      const focal = baseRadius * 3.8;

      // Pitch shifts visual hue temperature smoothly:
      // low warm voice (pitch ~0) -> magenta/violet, high bright voice (pitch ~1) -> electric cyan/ice
      const pitchShift = isRecording ? (pitch - 0.45) * 0.48 : 0;

      ctx.save();
      ctx.scale(dpr, dpr);

      // 1. Deep midnight-indigo stage backdrop
      ctx.globalCompositeOperation = 'source-over';
      ctx.fillStyle = '#040424';
      ctx.fillRect(0, 0, width, height);

      // Voice-tune atmospheric inner halo behind the particle sphere
      const haloRadius = baseRadius * (1.36 + level * 0.42 + bass * 0.24);
      const halo = ctx.createRadialGradient(cx, cy, baseRadius * 0.06, cx, cy, haloRadius);
      if (isRecording) {
        // Interpolate halo glow between warm violet-magenta (low tune) and bright electric cyan (high tune)
        const innerR = Math.round(182 - pitch * 145);
        const innerG = Math.round(48 + pitch * 168);
        const innerB = Math.round(234 + pitch * 16);
        const midR = Math.round(126 - pitch * 96);
        const midG = Math.round(88 + pitch * 124);
        const midB = Math.round(224 + pitch * 26);

        const innerAlpha = Math.min(0.52, 0.18 + level * 0.26 + bass * 0.12);
        const midAlpha = Math.min(0.3, 0.09 + level * 0.14 + treble * 0.08);

        halo.addColorStop(0, `rgba(${innerR}, ${innerG}, ${innerB}, ${innerAlpha.toFixed(3)})`);
        halo.addColorStop(0.5, `rgba(${midR}, ${midG}, ${midB}, ${midAlpha.toFixed(3)})`);
        halo.addColorStop(1, 'rgba(4, 4, 36, 0)');
      } else if (activePhase === 'uploading') {
        halo.addColorStop(0, 'rgba(34, 211, 238, 0.24)');
        halo.addColorStop(0.55, 'rgba(192, 38, 211, 0.13)');
        halo.addColorStop(1, 'rgba(4, 4, 36, 0)');
      } else {
        halo.addColorStop(0, 'rgba(109, 40, 217, 0.16)');
        halo.addColorStop(0.55, 'rgba(14, 116, 144, 0.08)');
        halo.addColorStop(1, 'rgba(4, 4, 36, 0)');
      }
      ctx.fillStyle = halo;
      ctx.fillRect(0, 0, width, height);

      const bins = frequencyBinsRef.current;
      const phaseDim = activePhase === 'paused' ? 0.56 : activePhase === 'idle' ? 0.88 : 1.0;

      // 1b. Expanding Syllable-Triggered Sonic Shockwave Ripples (during recording)
      if (ripples.length > 0) {
        ctx.globalCompositeOperation = 'lighter';
        for (let i = 0; i < ripples.length; i += 1) {
          const rip = ripples[i];
          const progress = rip.age / rip.maxAge;
          const easeOut = 1 - Math.pow(1 - progress, 2.4);
          const ringRadius = baseRadius * (0.68 + easeOut * (0.72 + rip.strength * 0.28));
          const ringAlpha = (1 - progress) * (0.28 + rip.strength * 0.26) * phaseDim;
          if (ringAlpha <= 0.01) continue;

          const [rr, rg, rb] = samplePalette(0.24 + rip.pitch * 0.42, 0.55 + rip.strength * 0.35);
          ctx.strokeStyle = `rgba(${rr}, ${rg}, ${rb}, ${ringAlpha.toFixed(3)})`;
          ctx.lineWidth = Math.max(0.75, (2.2 - progress * 1.5) * scaleFactor);
          ctx.beginPath();
          ctx.arc(cx, cy, ringRadius, 0, Math.PI * 2);
          ctx.stroke();
        }
      }

      // 2. Core 3D Fibonacci Particle Sphere (expands & breathes gracefully with bass/mid/treble tune)
      ctx.globalCompositeOperation = 'lighter';
      const coreRotY = time * 0.44 + smoothedTiltY;
      const coreRotX = Math.sin(time * 0.28) * 0.4 + 0.24 + smoothedTiltX;
      const coreRadius = isRecording
        ? baseRadius * (0.52 + level * 0.1 + bass * 0.06)
        : baseRadius * (0.56 + level * 0.06);

      for (let i = 0; i < CORE_POINTS.length; i += 1) {
        const pt = CORE_POINTS[i];
        const binIndex = i % bins.length;
        const binVal = isRecording ? bins[binIndex] ?? 0 : 0;

        const absLat = Math.abs(pt.lat) / (Math.PI * 0.5);
        const bandEnergy = isRecording
          ? (1 - absLat) * bass * 0.08 +
            (1 - Math.abs(absLat - 0.5) * 2) * mid * 0.09 +
            absLat * treble * 0.1
          : 0;

        const pitchWaveFreq = isRecording ? 3.2 + pitch * 3.8 : 4.0;
        const ripple =
          1 +
          Math.sin(pt.lat * pitchWaveFreq + time * (1.8 + level * 1.6) + pt.lon * 2) *
            (0.025 + level * 0.075 + mid * 0.04) +
          binVal * 0.11 +
          bandEnergy;

        const [rx, ry, rz] = rotate3D(
          pt.x * ripple,
          pt.y * ripple,
          pt.z * ripple,
          coreRotX,
          coreRotY,
          time * 0.15,
        );

        const persp = focal / (focal - rz * coreRadius);
        const sx = cx + rx * coreRadius * persp;
        const sy = cy + ry * coreRadius * persp;

        const depthNorm = (rz + 1) * 0.5;
        const alpha = Math.min(
          0.92,
          (0.14 + depthNorm * 0.62 + binVal * 0.18 + treble * 0.1) * phaseDim,
        );
        const dotSize = Math.min(
          2.6 * scaleFactor,
          (0.68 + depthNorm * 0.92 + binVal * 0.55 + bass * 0.22) * persp * scaleFactor,
        );

        const colorT =
          0.12 +
          pitchShift +
          (pt.lat / Math.PI + 0.5) * 0.5 +
          Math.sin(time * 0.4 + pt.seed * 6) * 0.08;
        const [r, g, b] = samplePalette(
          colorT,
          depthNorm * 0.45 + level * 0.4 + binVal * 0.28 + treble * 0.2,
        );

        ctx.fillStyle = `rgba(${r}, ${g}, ${b}, ${alpha.toFixed(3)})`;
        const rad = Math.max(0.55, dotSize);
        if (rad < 1.5) {
          const diam = rad * 1.9;
          ctx.fillRect(sx - rad, sy - rad, diam, diam);
        } else {
          ctx.beginPath();
          ctx.arc(sx, sy, rad, 0, Math.PI * 2);
          ctx.fill();
        }
      }

      // 3. Flowing 3D Luminous Striated Acoustic Ribbon Curtains (sculpted smoothly by live voice tune)
      const waveAmpBase = isRecording
        ? 0.16 + level * 0.28 + mid * 0.14 + bass * 0.08
        : activePhase === 'uploading'
          ? 0.3
          : activePhase === 'streaming'
            ? 0.23
            : activePhase === 'paused'
              ? 0.12
              : 0.2;

      // Deep voices create sweeping broad folds; high bright voices create tighter shimmering harmonic ripples
      const pitchFreqScale = isRecording ? 0.78 + pitch * 0.74 : 1.0;

      ctx.lineCap = 'round';

      for (let rIdx = 0; rIdx < RIBBONS.length; rIdx += 1) {
        const ribbon = RIBBONS[rIdx];
        const orbT = time * ribbon.speed + ribbon.phaseOffset;

        const rotX =
          ribbon.tiltX +
          Math.sin(time * 0.36 + rIdx * 1.7) * (0.4 + level * 0.22) +
          smoothedTiltX;
        const rotY = ribbon.tiltY + orbT * 0.78 + smoothedTiltY;
        const rotZ =
          ribbon.tiltZ +
          Math.cos(time * 0.31 + rIdx * 1.3) * (0.34 + bass * 0.18);

        const dynamicWaveFreq = ribbon.waveFreq * pitchFreqScale;

        for (let s = 0; s < ribbon.strands; s += 1) {
          const vNorm = ribbon.strands > 1 ? (s / (ribbon.strands - 1)) * 2 - 1 : 0;
          const isRimStrand = s === 0 || s === ribbon.strands - 1;
          const edgeEmphasis = isRimStrand
            ? 1.58 + treble * 0.28
            : 1 - Math.pow(Math.abs(vNorm), 2.1) * 0.48;

          const chunkSize = 8;
          const ptsX: number[] = [];
          const ptsY: number[] = [];
          const ptsZ: number[] = [];
          const ptsP: number[] = [];
          const ptsBin: number[] = [];

          for (let k = 0; k < ribbon.samples; k += 1) {
            const u = k / (ribbon.samples - 1);
            const binIdx = Math.floor(u * (bins.length - 1));
            const bPrev = bins[Math.max(0, binIdx - 1)] ?? 0;
            const bCurr = bins[binIdx] ?? 0;
            const bNext = bins[Math.min(bins.length - 1, binIdx + 1)] ?? 0;
            const binEnergy = isRecording ? (bPrev + bCurr * 2 + bNext) * 0.25 : 0;

            const theta = (u - 0.5) * ribbon.arcSpan + orbT * 0.52;
            const foldWave =
              Math.sin(u * Math.PI * dynamicWaveFreq + time * (1.6 + level * 1.1) + rIdx) *
              waveAmpBase;
            const crossRipple =
              Math.cos(vNorm * (2.0 + pitch * 0.95) + u * Math.PI * 2.6 - time * 1.9) *
              (0.08 + level * 0.14 + binEnergy * 0.12);

            const phi =
              vNorm * ribbon.curtainWidth +
              foldWave * (0.68 + 0.32 * Math.cos(vNorm * Math.PI * 0.5)) +
              crossRipple;

            const radial =
              baseRadius *
              ribbon.radiusScale *
              (0.88 +
                (isRecording ? bass * 0.06 + level * 0.05 : 0) +
                Math.sin(
                  u * Math.PI * (2.0 + pitch * 0.65) +
                    vNorm * ribbon.foldTwist +
                    time * 1.35,
                ) *
                  (0.1 + waveAmpBase * 0.32) +
                binEnergy * 0.12);

            const cosPhi = Math.cos(phi);
            const px = radial * cosPhi * Math.cos(theta);
            const py = radial * Math.sin(phi);
            const pz = radial * cosPhi * Math.sin(theta);

            const [rx, ry, rz] = rotate3D(px, py, pz, rotX, rotY, rotZ);
            const persp = focal / (focal - rz);
            ptsX.push(cx + rx * persp);
            ptsY.push(cy + ry * persp);
            ptsZ.push(rz);
            ptsP.push(persp);
            ptsBin.push(binEnergy);
          }

          for (let k = 0; k < ribbon.samples - 1; k += chunkSize) {
            const endK = Math.min(ribbon.samples - 1, k + chunkSize);
            const midK = Math.floor((k + endK) * 0.5);
            const u = midK / (ribbon.samples - 1);
            const arcFade = Math.sin(u * Math.PI);
            if (arcFade <= 0.04) continue;

            const rz = ptsZ[midK];
            const persp = ptsP[midK];
            const binEnergy = ptsBin[midK];
            const depthNorm = Math.max(0, Math.min(1, (rz / baseRadius + 1.1) / 2.2));
            const crestGlow = Math.pow(
              Math.abs(Math.sin(u * Math.PI * dynamicWaveFreq + time * 1.7)),
              1.4,
            );

            const strokeAlpha = Math.min(
              0.92,
              (0.085 +
                depthNorm * 0.26 +
                crestGlow * 0.18 +
                binEnergy * 0.24 +
                (isRecording ? level * 0.12 : 0)) *
                arcFade *
                edgeEmphasis *
                phaseDim,
            );
            if (strokeAlpha <= 0.025) continue;

            const palettePos =
              ribbon.hueShift +
              pitchShift +
              u * 0.72 +
              (vNorm + 1) * 0.12 +
              Math.sin(time * 0.35) * 0.06;
            const [cr, cg, cb] = samplePalette(
              palettePos,
              (isRimStrand ? 0.82 : 0.35) +
                crestGlow * 0.38 +
                level * 0.32 +
                binEnergy * 0.24 +
                treble * 0.2,
            );

            ctx.strokeStyle = `rgba(${cr}, ${cg}, ${cb}, ${strokeAlpha.toFixed(3)})`;
            ctx.lineWidth =
              (isRimStrand
                ? (1.15 + depthNorm * 0.85 + level * 0.48 + binEnergy * 0.25) * persp
                : (0.65 + depthNorm * 0.42 + binEnergy * 0.2) * persp) * scaleFactor;
            ctx.beginPath();
            ctx.moveTo(ptsX[k], ptsY[k]);
            for (let j = k + 1; j < endK; j += 1) {
              const mx = (ptsX[j] + ptsX[j + 1]) * 0.5;
              const my = (ptsY[j] + ptsY[j + 1]) * 0.5;
              ctx.quadraticCurveTo(ptsX[j], ptsY[j], mx, my);
            }
            ctx.lineTo(ptsX[endK], ptsY[endK]);
            ctx.stroke();

            if (depthNorm > 0.38) {
              const dotAlpha = Math.min(0.88, strokeAlpha * (1.12 + treble * 0.3));
              ctx.fillStyle = `rgba(${cr}, ${cg}, ${cb}, ${dotAlpha.toFixed(3)})`;
              const rDot =
                (isRimStrand ? 1.15 + treble * 0.35 : 0.8 + binEnergy * 0.28) *
                persp *
                scaleFactor;
              ctx.fillRect(ptsX[midK] - rDot * 0.5, ptsY[midK] - rDot * 0.5, rDot, rDot);
            }
          }
        }
      }

      ctx.restore();
    };

    const tick = (now: number) => {
      const dt = Math.min(0.05, Math.max(0.001, (now - lastTs) / 1000));
      lastTs = now;

      const activePhase = phaseRef.current;
      const isRecording = activePhase === 'recording';
      const tune = voiceTuneRef?.current;

      const rawLevel = isRecording
        ? (tune ? tune.level : audioLevelRef.current)
        : 0;
      const rawBass = isRecording && tune ? tune.bass : 0;
      const rawMid = isRecording && tune ? tune.mid : 0;
      const rawTreble = isRecording && tune ? tune.treble : 0;
      const rawPitch = isRecording && tune && tune.isSpeaking ? tune.pitchNorm : 0.45;
      const rawPulse = isRecording && tune ? tune.peakPulse : 0;

      // Fast attack when voice rises, smooth musical decay when voice pauses
      const levelLerp = rawLevel > smoothedLevel ? Math.min(1, dt * 18) : Math.min(1, dt * 6.5);
      const bandLerp = Math.min(1, dt * 13);
      const pitchLerp = Math.min(1, dt * 6.0);

      const targetLevel = isRecording
        ? Math.pow(Math.min(1, rawLevel), 0.78)
        : activePhase === 'uploading'
          ? 0.38
          : activePhase === 'streaming'
            ? 0.22
            : activePhase === 'paused'
              ? 0.03
              : 0.08;

      smoothedLevel += (targetLevel - smoothedLevel) * levelLerp;
      smoothedBass += (rawBass - smoothedBass) * bandLerp;
      smoothedMid += (rawMid - smoothedMid) * bandLerp;
      smoothedTreble += (rawTreble - smoothedTreble) * bandLerp;
      smoothedPitch += (rawPitch - smoothedPitch) * pitchLerp;

      const targetSpeed = isRecording
        ? 0.45 + smoothedLevel * 1.95 + smoothedTreble * 0.55
        : activePhase === 'uploading'
          ? 1.85
          : activePhase === 'streaming'
            ? 0.85
            : activePhase === 'paused'
              ? 0.14
              : 0.52;

      smoothedEnergy += (targetSpeed - smoothedEnergy) * Math.min(1, dt * 7.5);
      simTime += dt * smoothedEnergy;

      // Smooth subtle pointer tilt
      const tiltLerp = Math.min(1, dt * 6);
      smoothedTiltX += (targetTiltRef.current.x - smoothedTiltX) * tiltLerp;
      smoothedTiltY += (targetTiltRef.current.y - smoothedTiltY) * tiltLerp;

      // Spawn expanding sonic ripple rings on vocal syllable onsets
      rippleCooldown = Math.max(0, rippleCooldown - dt);
      if (isRecording && rawPulse > 0.28 && rippleCooldown <= 0 && ripples.length < 5) {
        ripples.push({
          age: 0,
          maxAge: 1.05,
          pitch: smoothedPitch,
          strength: Math.min(1, rawPulse * 0.75 + smoothedLevel * 0.45),
        });
        rippleCooldown = 0.24;
      }

      for (let i = ripples.length - 1; i >= 0; i -= 1) {
        ripples[i].age += dt;
        if (ripples[i].age >= ripples[i].maxAge) {
          ripples.splice(i, 1);
        }
      }

      renderFrame(
        simTime,
        smoothedLevel,
        smoothedBass,
        smoothedMid,
        smoothedTreble,
        smoothedPitch,
      );

      if (!reducedMotion && !frozenRef.current) {
        rafId = window.requestAnimationFrame(tick);
      }
    };

    if (reducedMotion || frozen) {
      renderFrame(simTime, 0.2, 0.12, 0.12, 0.1, 0.45);
    } else {
      rafId = window.requestAnimationFrame(tick);
    }

    return () => {
      if (rafId) window.cancelAnimationFrame(rafId);
      resizeObserver?.disconnect();
      motionQuery?.removeEventListener?.('change', handleMotionChange);
    };
  }, [audioLevelRef, frequencyBinsRef, voiceTuneRef, frozen]);

  return (
    <canvas
      ref={canvasRef}
      aria-hidden="true"
      onPointerMove={(e) => {
        const rect = e.currentTarget.getBoundingClientRect();
        if (rect.width <= 0 || rect.height <= 0) return;
        const nx = ((e.clientX - rect.left) / rect.width - 0.5) * 2;
        const ny = ((e.clientY - rect.top) / rect.height - 0.5) * 2;
        targetTiltRef.current = {
          x: Math.max(-0.18, Math.min(0.18, ny * 0.16)),
          y: Math.max(-0.18, Math.min(0.18, nx * 0.16)),
        };
      }}
      onPointerLeave={() => {
        targetTiltRef.current = { x: 0, y: 0 };
      }}
      className={`block w-full h-full ${className}`}
    />
  );
}
