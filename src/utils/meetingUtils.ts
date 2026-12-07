export const MEETING_MAX_UPLOAD_BYTES = 25 * 1024 * 1024; // 25 MB
export const MEETING_ACCEPTED_MIME_TYPES = new Set([
  'audio/wav',
  'audio/wave',
  'audio/x-wav',
  'audio/mpeg',
  'audio/mp3',
  'audio/mp4',
  'audio/m4a',
  'audio/x-m4a',
  'audio/aac',
  'audio/webm',
  'audio/ogg',
  'audio/flac',
  'audio/x-flac',
  'video/webm',
]);

export const MEETING_ACCEPTED_EXTENSIONS = new Set([
  'wav',
  'mp3',
  'm4a',
  'aac',
  'webm',
  'ogg',
  'oga',
  'opus',
  'flac',
  'mp4',
]);

export type MeetingFileValidationResult =
  | { ok: true }
  | { ok: false; code: 'EMPTY_FILE' | 'FILE_TOO_LARGE' | 'UNSUPPORTED_TYPE' };

export function validateMeetingAudioFile(file: {
  size: number;
  type?: string;
  name?: string;
}): MeetingFileValidationResult {
  if (!file || typeof file.size !== 'number' || file.size <= 0) {
    return { ok: false, code: 'EMPTY_FILE' };
  }
  if (file.size > MEETING_MAX_UPLOAD_BYTES) {
    return { ok: false, code: 'FILE_TOO_LARGE' };
  }

  const normalizedType = (file.type || '').split(';')[0].trim().toLowerCase();
  const ext = (file.name || '').split('.').pop()?.trim().toLowerCase() || '';

  const mimeOk =
    normalizedType.startsWith('audio/') ||
    MEETING_ACCEPTED_MIME_TYPES.has(normalizedType);
  const extOk = ext !== '' && MEETING_ACCEPTED_EXTENSIONS.has(ext);

  if (!mimeOk && !extOk) {
    return { ok: false, code: 'UNSUPPORTED_TYPE' };
  }
  return { ok: true };
}

export function formatMeetingDuration(totalSeconds: number): string {
  const safe = Number.isFinite(totalSeconds) && totalSeconds > 0 ? Math.floor(totalSeconds) : 0;
  const hrs = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  if (hrs > 0) {
    return `${String(hrs).padStart(2, '0')}:${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
  }
  return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

export function formatAudioSize(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 KB';
  if (bytes < 1024 * 1024) {
    return `${Math.max(1, Math.round(bytes / 1024))} KB`;
  }
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export function extractTranscriptText(payload: unknown): string {
  if (typeof payload === 'string') {
    return payload.trim();
  }
  if (Array.isArray(payload)) {
    return payload
      .map((item) => extractTranscriptText(item))
      .filter(Boolean)
      .join(' ')
      .trim();
  }
  if (payload && typeof payload === 'object') {
    const record = payload as Record<string, unknown>;
    const keys = [
      'text',
      'transcript',
      'transcription',
      'result',
      'output',
      'content',
      'speech',
      'message',
      'data',
    ];
    for (const key of keys) {
      if (key in record && record[key] !== undefined && record[key] !== null) {
        const extracted = extractTranscriptText(record[key]);
        if (extracted) return extracted;
      }
    }
  }
  return '';
}

export function extractSummaryText(payload: unknown): string {
  if (typeof payload === 'string') {
    return payload.trim();
  }
  if (Array.isArray(payload)) {
    return payload
      .map((item) => extractSummaryText(item))
      .filter(Boolean)
      .join('\n')
      .trim();
  }
  if (payload && typeof payload === 'object') {
    const record = payload as Record<string, unknown>;
    const keys = [
      'summary',
      'summary_text',
      'summarized_text',
      'result',
      'output',
      'text',
      'content',
      'message',
      'data',
    ];
    for (const key of keys) {
      if (key in record && record[key] !== undefined && record[key] !== null) {
        const extracted = extractSummaryText(record[key]);
        if (extracted) return extracted;
      }
    }
  }
  return '';
}

/**
 * Splits English, Khmer, or mixed-language transcripts into natural streaming chunks
 * so both space-delimited Latin text and continuous Khmer script reveal fluidly.
 */
export function tokenizeForStream(text: string): string[] {
  if (!text) return [];
  const rawRuns = text.match(/(\S+|\s+)/g) ?? [];
  const tokens: string[] = [];

  for (const run of rawRuns) {
    if (/^\s+$/.test(run)) {
      if (tokens.length > 0) {
        tokens[tokens.length - 1] += run;
      } else {
        tokens.push(run);
      }
      continue;
    }

    // Long continuous Khmer or CJK runs without spaces: split every ~4-6 code points
    // while keeping Khmer combining signs / coeng subscripts attached cleanly.
    const chars = Array.from(run);
    if (chars.length <= 10) {
      tokens.push(run);
      continue;
    }

    let current = '';
    let baseCount = 0;
    for (let i = 0; i < chars.length; i += 1) {
      const ch = chars[i];
      const code = ch.codePointAt(0) ?? 0;
      const isKhmerDependent =
        (code >= 0x17b6 && code <= 0x17d3) || // Khmer vowels & signs
        code === 0x17dd || // Khmer atthacan
        code === 0x17d2; // Khmer coeng (subscript joiner)
      const prevWasCoeng = i > 0 && (chars[i - 1].codePointAt(0) ?? 0) === 0x17d2;

      current += ch;
      if (!isKhmerDependent && !prevWasCoeng) {
        baseCount += 1;
      }

      const nextCode = i + 1 < chars.length ? (chars[i + 1].codePointAt(0) ?? 0) : 0;
      const nextIsDependent =
        (nextCode >= 0x17b6 && nextCode <= 0x17d3) ||
        nextCode === 0x17dd ||
        nextCode === 0x17d2;

      if (baseCount >= 4 && !nextIsDependent && code !== 0x17d2) {
        tokens.push(current);
        current = '';
        baseCount = 0;
      }
    }
    if (current) {
      tokens.push(current);
    }
  }

  return tokens;
}

export function countTranscriptStats(text: string): {
  words: number;
  characters: number;
} {
  const trimmed = text.trim();
  if (!trimmed) return { words: 0, characters: 0 };
  const words = trimmed.split(/\s+/).filter(Boolean).length;
  return {
    words,
    characters: Array.from(trimmed).length,
  };
}

export function buildMeetingTranscriptFilename(now: Date = new Date()): string {
  const pad = (n: number) => String(n).padStart(2, '0');
  const stamp = [
    now.getFullYear(),
    pad(now.getMonth() + 1),
    pad(now.getDate()),
    '-',
    pad(now.getHours()),
    pad(now.getMinutes()),
  ].join('');
  return `meeting-transcript-${stamp}.txt`;
}

export function buildMeetingSummaryFilename(now: Date = new Date()): string {
  const pad = (n: number) => String(n).padStart(2, '0');
  const stamp = [
    now.getFullYear(),
    pad(now.getMonth() + 1),
    pad(now.getDate()),
    '-',
    pad(now.getHours()),
    pad(now.getMinutes()),
  ].join('');
  return `meeting-summary-${stamp}.txt`;
}

export interface MicPermissionCheckContext {
  permissionState: 'granted' | 'denied' | 'prompt' | 'unknown';
  hasLabeledAudioInput: boolean;
  previouslyAllowed: boolean;
}

/**
 * Determines whether the microphone permission dialog should auto-open on Meeting page load.
 * Never re-prompts once the microphone has already been allowed (via Permissions API,
 * labeled audioinput devices, or remembered user grant), unless permission is explicitly denied.
 */
export function shouldAutoOpenMicPermissionDialog(
  ctx: MicPermissionCheckContext,
): boolean {
  if (ctx.permissionState === 'granted') {
    return false;
  }
  if (ctx.permissionState === 'denied') {
    return true;
  }
  if (ctx.hasLabeledAudioInput || ctx.previouslyAllowed) {
    return false;
  }
  return true;
}

/**
 * Downsamples mono float PCM samples and encodes a standard 16-bit PCM RIFF/WAVE ArrayBuffer.
 * Producing 16 kHz mono WAV guarantees universal compatibility with Python ASR backends
 * (Whisper, torchaudio, soundfile, librosa) while keeping file size compact (~1.9 MB/min).
 */
export function encodeMonoPcmToWav(
  samples: Float32Array,
  sourceSampleRate: number,
  targetSampleRate = 16000,
): ArrayBuffer {
  const safeTargetRate = Math.max(8000, Math.min(48000, Math.round(targetSampleRate)));
  const ratio = sourceSampleRate > safeTargetRate ? sourceSampleRate / safeTargetRate : 1;
  const outputSampleRate = ratio > 1 ? safeTargetRate : Math.round(sourceSampleRate);
  const outputLength = Math.max(1, Math.floor(samples.length / ratio));

  const dataByteLength = outputLength * 2; // 16-bit mono
  const buffer = new ArrayBuffer(44 + dataByteLength);
  const view = new DataView(buffer);

  const writeAscii = (offset: number, str: string) => {
    for (let i = 0; i < str.length; i += 1) {
      view.setUint8(offset + i, str.charCodeAt(i));
    }
  };

  writeAscii(0, 'RIFF');
  view.setUint32(4, 36 + dataByteLength, true);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  view.setUint32(16, 16, true); // PCM chunk size
  view.setUint16(20, 1, true); // PCM format
  view.setUint16(22, 1, true); // mono
  view.setUint32(24, outputSampleRate, true);
  view.setUint32(28, outputSampleRate * 2, true); // byte rate
  view.setUint16(32, 2, true); // block align
  view.setUint16(34, 16, true); // bits per sample
  writeAscii(36, 'data');
  view.setUint32(40, dataByteLength, true);

  let offset = 44;
  for (let i = 0; i < outputLength; i += 1) {
    let sample = 0;
    if (ratio > 1) {
      const start = Math.floor(i * ratio);
      const end = Math.min(samples.length, Math.floor((i + 1) * ratio));
      let sum = 0;
      let count = 0;
      for (let j = start; j < end; j += 1) {
        sum += samples[j];
        count += 1;
      }
      sample = count > 0 ? sum / count : 0;
    } else {
      sample = samples[i] ?? 0;
    }

    const clamped = Math.max(-1, Math.min(1, sample));
    view.setInt16(offset, clamped < 0 ? clamped * 0x8000 : clamped * 0x7fff, true);
    offset += 2;
  }

  return buffer;
}

export interface VoiceTuneMetrics {
  /** Overall conversational loudness [0..1] with soft noise-floor gating */
  level: number;
  /** Low vocal warmth / chest resonance (80–300 Hz) [0..1] */
  bass: number;
  /** Core speech formants & vowels (300–1400 Hz) [0..1] */
  mid: number;
  /** Crisp consonants & bright harmonic shimmer (1400–4800 Hz) [0..1] */
  treble: number;
  /** Perceived voice tune / pitch brightness [0..1] (0 = deep warm bass, 1 = high bright tune) */
  pitchNorm: number;
  /** Syllable / phrase onset transient burst [0..1] for triggering sonic ripples */
  peakPulse: number;
  /** True when active speech exceeds the background noise gate */
  isSpeaking: boolean;
}

export function createIdleVoiceTune(): VoiceTuneMetrics {
  return {
    level: 0,
    bass: 0,
    mid: 0,
    treble: 0,
    pitchNorm: 0.45,
    peakPulse: 0,
    isSpeaking: false,
  };
}

/**
 * Extracts real-time voice tune features (loudness, bass/mid/treble energy,
 * pitch/spectral brightness, and syllable onset transient pulse) from Web Audio
 * time-domain and FFT frequency-domain buffers.
 */
export function analyzeVoiceTune(
  timeData: Uint8Array,
  freqData: Uint8Array,
  sampleRate = 48000,
  prevLevel = 0,
): VoiceTuneMetrics {
  if (timeData.length === 0 || freqData.length === 0) {
    return createIdleVoiceTune();
  }

  // 1. RMS loudness with soft noise-floor gate
  let sumSquares = 0;
  for (let i = 0; i < timeData.length; i += 1) {
    const centered = (timeData[i] - 128) / 128;
    sumSquares += centered * centered;
  }
  const rms = Math.sqrt(sumSquares / timeData.length);
  const noiseFloor = 0.012;
  const gatedRms = Math.max(0, rms - noiseFloor);
  const level = Math.min(1, gatedRms * 4.2);

  // 2. Frequency band energies (Hz per FFT bin = sampleRate / (2 * freqData.length))
  const safeRate = sampleRate > 0 ? sampleRate : 48000;
  const binHz = safeRate / (2 * freqData.length);

  let bassSum = 0;
  let bassCount = 0;
  let midSum = 0;
  let midCount = 0;
  let trebleSum = 0;
  let trebleCount = 0;

  let weightedFreqSum = 0;
  let totalWeight = 0;

  for (let i = 1; i < freqData.length; i += 1) {
    const hz = i * binHz;
    if (hz < 70 || hz > 5200) continue;
    const mag = freqData[i] / 255;

    if (hz < 300) {
      bassSum += mag;
      bassCount += 1;
    } else if (hz < 1400) {
      midSum += mag;
      midCount += 1;
    } else {
      trebleSum += mag;
      trebleCount += 1;
    }

    // Weight spectral centroid strongly inside human vocal range (80–3600 Hz)
    if (hz >= 80 && hz <= 3600 && mag > 0.04) {
      const w = mag * mag;
      weightedFreqSum += hz * w;
      totalWeight += w;
    }
  }

  const bass = bassCount > 0 ? Math.min(1, (bassSum / bassCount) * 1.45) : 0;
  const mid = midCount > 0 ? Math.min(1, (midSum / midCount) * 1.6) : 0;
  const treble = trebleCount > 0 ? Math.min(1, (trebleSum / trebleCount) * 1.9) : 0;

  // Fallback level boost from spectral magnitude when time-domain buffer is flat/synthetic
  const spectralLevel = Math.min(1, bass * 0.42 + mid * 0.62 + treble * 0.38);
  const effectiveLevel = Math.max(level, spectralLevel * 0.85);
  const isSpeaking = effectiveLevel > 0.075;

  // 3. Log-scaled vocal pitch / brightness tune [0..1] (110 Hz -> 0.0, 2200 Hz -> 1.0)
  let pitchNorm = 0.45;
  if (totalWeight > 0.0005) {
    const centroidHz = weightedFreqSum / totalWeight;
    const minLog = Math.log2(110);
    const maxLog = Math.log2(2200);
    const rawNorm = (Math.log2(Math.max(110, centroidHz)) - minLog) / (maxLog - minLog);
    pitchNorm = Math.max(0, Math.min(1, rawNorm));
  }

  // 4. Syllable / vocal transient burst detection
  const delta = effectiveLevel - prevLevel;
  const peakPulse =
    isSpeaking && delta > 0.055 ? Math.min(1, (delta - 0.04) * 3.6) : 0;

  return {
    level: effectiveLevel,
    bass,
    mid,
    treble,
    pitchNorm,
    peakPulse,
    isSpeaking,
  };
}

