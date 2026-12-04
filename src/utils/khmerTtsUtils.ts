export const MAX_VOICE_SECONDS = 40;
export const KHMER_CHARS_PER_SECOND = 9;
export const MAX_KHMER_TTS_CHARS = MAX_VOICE_SECONDS * KHMER_CHARS_PER_SECOND; // 360 characters (~40s)
export const KHMER_TTS_MODEL_ID = 'khmerttsopensource/khmer-tts';
export const DEFAULT_KHMER_TTS_API_URL = 'https://thornith-khmer-to-speech.hf.space/api/tts';

export type KhmerVoiceGender = 'woman' | 'man';

/**
 * Normalizes any voice selection string to the strict allowlist ('woman' | 'man').
 */
export function normalizeKhmerVoiceGender(raw: unknown): KhmerVoiceGender {
  if (typeof raw !== 'string') return 'woman';
  const normalized = raw.trim().toLowerCase();
  if (normalized === 'man' || normalized === 'boy' || normalized === 'male') {
    return 'man';
  }
  return 'woman';
}

/**
 * Maps UI voice selection to the upstream Khmer TTS Space voice identifier.
 */
export function mapVoiceGenderToApiValue(gender: KhmerVoiceGender): 'Girl' | 'Boy' {
  return gender === 'man' ? 'Boy' : 'Girl';
}

const KHMER_SCRIPT_REGEX = /[\u1780-\u17FF\u19E0-\u19FF]/;
const CONTROL_CHARS_REGEX = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g;
const PAUSE_PUNCTUATION_REGEX = /[។៕.,!?;:\n]/g;

export interface KhmerTtsValidationResult {
  valid: boolean;
  errorKey:
    | 'fun_error_empty'
    | 'fun_error_too_long'
    | 'fun_error_khmer_required'
    | null;
  charCount: number;
  estimatedSeconds: number;
  remainingChars: number;
}

export interface KhmerVoicePreset {
  id: string;
  labelKey: string;
  text: string;
}

export const KHMER_VOICE_PRESETS: KhmerVoicePreset[] = [
  {
    id: 'greeting',
    labelKey: 'fun_preset_greeting',
    text: 'សួស្តីអ្នកទាំងអស់គ្នា! សូមស្វាគមន៍មកកាន់ Release Today ថ្ងៃនេះសូមជូនពរអ្នកជួបតែសំណាងល្អ និងសុខភាពល្អ។',
  },
  {
    id: 'headline',
    labelKey: 'fun_preset_news',
    text: 'ព័ត៌មានទាន់ហេតុការណ៍ថ្ងៃនេះ! បច្ចេកវិទ្យាបញ្ញាសិប្បនិម្មិតកំពុងជួយឱ្យការអាន និងស្ដាប់ភាសាខ្មែរកាន់តែងាយស្រួល និងរហ័សជាងមុន។',
  },
  {
    id: 'proverb',
    labelKey: 'fun_preset_proverb',
    text: 'តក់ៗពេញបំពង់ ឆុងៗកំពប់អស់។ ការព្យាយាមបន្តិចម្ដងៗជារៀងរាល់ថ្ងៃ នឹងនាំយើងទៅដល់ភាពជោគជ័យពិតប្រាកដ។',
  },
  {
    id: 'fun_note',
    labelKey: 'fun_preset_fun',
    text: 'តោះសាកល្បងស្តាប់សំឡេងខ្មែរលេងៗ! អ្នកអាចវាយអក្សរខ្មែរ រួចបង្កើតជាសំឡេង ទាញយក ឬចែករំលែកទៅមិត្តភក្តិបានភ្លាមៗ។',
  },
];

/**
 * Strips non-printable control characters while preserving Khmer text, spaces, and newlines.
 */
export function sanitizeKhmerTtsText(raw: string): string {
  return raw.replace(CONTROL_CHARS_REGEX, '').replace(/\r\n/g, '\n');
}

/**
 * Counts Unicode code points (safe for Khmer combining marks and emoji).
 */
export function countUnicodeChars(text: string): number {
  return Array.from(sanitizeKhmerTtsText(text)).length;
}

/**
 * Clamps user input cleanly to MAX_KHMER_TTS_CHARS Unicode code points.
 */
export function clampKhmerTtsText(text: string, maxChars = MAX_KHMER_TTS_CHARS): string {
  const clean = sanitizeKhmerTtsText(text);
  const chars = Array.from(clean);
  if (chars.length <= maxChars) return clean;
  return chars.slice(0, maxChars).join('');
}

/**
 * Checks whether the input contains at least one Khmer Unicode character.
 */
export function containsKhmerScript(text: string): boolean {
  return KHMER_SCRIPT_REGEX.test(text);
}

/**
 * Estimates spoken audio duration in seconds (capped visually at MAX_VOICE_SECONDS)
 * using Khmer speaking cadence (~9 chars/sec) plus brief punctuation pauses.
 */
export function estimateVoiceDurationSeconds(text: string): number {
  const trimmed = sanitizeKhmerTtsText(text).trim();
  if (!trimmed) return 0;

  const compactLength = Array.from(trimmed.replace(/\s+/g, ' ')).length;
  const pauseMatches = trimmed.match(PAUSE_PUNCTUATION_REGEX);
  const pauseSeconds = (pauseMatches ? pauseMatches.length : 0) * 0.25;
  const rawSeconds = compactLength / KHMER_CHARS_PER_SECOND + pauseSeconds;

  return Math.min(MAX_VOICE_SECONDS, Math.max(1, Math.round(rawSeconds)));
}

/**
 * Validates Khmer text input against the 40-second (360-character) limit and script rules.
 */
export function validateKhmerTtsInput(rawText: string): KhmerTtsValidationResult {
  const sanitized = sanitizeKhmerTtsText(rawText);
  const trimmed = sanitized.trim();
  const charCount = countUnicodeChars(sanitized);
  const remainingChars = Math.max(0, MAX_KHMER_TTS_CHARS - charCount);
  const estimatedSeconds = estimateVoiceDurationSeconds(trimmed);

  if (!trimmed) {
    return {
      valid: false,
      errorKey: 'fun_error_empty',
      charCount: 0,
      estimatedSeconds: 0,
      remainingChars: MAX_KHMER_TTS_CHARS,
    };
  }

  if (charCount > MAX_KHMER_TTS_CHARS) {
    return {
      valid: false,
      errorKey: 'fun_error_too_long',
      charCount,
      estimatedSeconds: MAX_VOICE_SECONDS,
      remainingChars: 0,
    };
  }

  if (!containsKhmerScript(trimmed)) {
    return {
      valid: false,
      errorKey: 'fun_error_khmer_required',
      charCount,
      estimatedSeconds,
      remainingChars,
    };
  }

  return {
    valid: true,
    errorKey: null,
    charCount,
    estimatedSeconds,
    remainingChars,
  };
}

/**
 * Maps an audio MIME type returned by Hugging Face to a safe file extension.
 */
export function getAudioExtensionFromMime(mimeType: string): string {
  const normalized = mimeType.split(';')[0].trim().toLowerCase();
  if (normalized === 'audio/wav' || normalized === 'audio/x-wav' || normalized === 'audio/wave') {
    return 'wav';
  }
  if (normalized === 'audio/mpeg' || normalized === 'audio/mp3') {
    return 'mp3';
  }
  if (normalized === 'audio/ogg') {
    return 'ogg';
  }
  if (normalized === 'audio/webm') {
    return 'webm';
  }
  if (normalized === 'audio/flac' || normalized === 'audio/x-flac') {
    return 'flac';
  }
  return 'wav';
}

/**
 * Builds a clean, portable filename for downloading generated audio.
 */
export function buildVoiceDownloadFilename(mimeType: string, now = new Date()): string {
  const ext = getAudioExtensionFromMime(mimeType);
  const pad = (n: number) => String(n).padStart(2, '0');
  const stamp = `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}-${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
  return `khmer-voice-${stamp}.${ext}`;
}

/**
 * Formats seconds as MM:SS with stable tabular digits.
 */
export function formatAudioTime(seconds: number): string {
  if (!Number.isFinite(seconds) || seconds <= 0) return '00:00';
  const clamped = Math.min(Math.floor(seconds), 3599);
  const mins = Math.floor(clamped / 60);
  const secs = clamped % 60;
  return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

export type VoiceSharePlatform = 'telegram' | 'facebook' | 'x' | 'linkedin';

/**
 * Builds safe social share URLs pointing back to the Khmer Voice Studio page with an excerpt.
 */
export function buildVoiceSocialShareUrl(
  platform: VoiceSharePlatform,
  pageUrl: string,
  khmerText: string,
): string {
  const snippet = Array.from(sanitizeKhmerTtsText(khmerText).trim())
    .slice(0, 90)
    .join('');
  const shareText = snippet
    ? `Listen to my Khmer AI voice clip on Release Today: "${snippet}${Array.from(khmerText.trim()).length > 90 ? '…' : ''}"`
    : 'Try the Khmer Voice Generator on Release Today!';

  const encodedUrl = encodeURIComponent(pageUrl);
  const encodedText = encodeURIComponent(shareText);

  switch (platform) {
    case 'telegram':
      return `https://t.me/share/url?url=${encodedUrl}&text=${encodedText}`;
    case 'facebook':
      return `https://www.facebook.com/sharer/sharer.php?u=${encodedUrl}&quote=${encodedText}`;
    case 'linkedin':
      return `https://www.linkedin.com/sharing/share-offsite/?url=${encodedUrl}`;
    case 'x':
      return `https://x.com/intent/tweet?url=${encodedUrl}&text=${encodedText}`;
  }
}

/**
 * Downsamples raw PCM samples into a fixed number of normalized bar heights (0.12 .. 1.0)
 * for the interactive audio waveform player.
 */
export function computeWaveformBars(samples: Float32Array, barCount = 56): number[] {
  if (barCount <= 0) return [];
  if (!samples || samples.length === 0) {
    return Array.from({ length: barCount }, () => 0.18);
  }

  const blockSize = Math.max(1, Math.floor(samples.length / barCount));
  const rawPeaks: number[] = [];
  let maxPeak = 0;

  for (let i = 0; i < barCount; i += 1) {
    const start = i * blockSize;
    const end = Math.min(samples.length, start + blockSize);
    let peak = 0;
    for (let j = start; j < end; j += 1) {
      const abs = Math.abs(samples[j]);
      if (abs > peak) peak = abs;
    }
    rawPeaks.push(peak);
    if (peak > maxPeak) maxPeak = peak;
  }

  const normalizer = maxPeak > 0.001 ? maxPeak : 1;
  return rawPeaks.map((p) => {
    const scaled = p / normalizer;
    return Number((0.12 + scaled * 0.88).toFixed(3));
  });
}

/**
 * Checks whether a URL targets a Gradio Space endpoint (*.hf.space without a custom REST /api/* path).
 */
export function isHuggingFaceSpaceUrl(rawUrl: string): boolean {
  try {
    const parsed = new URL(rawUrl);
    if (parsed.protocol !== 'https:' || !parsed.hostname.toLowerCase().endsWith('.hf.space')) {
      return false;
    }
    const cleanPath = parsed.pathname.replace(/\/+$/, '');
    if (cleanPath.startsWith('/api/')) {
      return false;
    }
    return true;
  } catch {
    return false;
  }
}

/**
 * Resolves a Gradio v4/v5 call endpoint URL from either a bare Space origin
 * or an explicit /gradio_api/call/<name> URL.
 */
export function resolveGradioCallUrl(spaceUrl: string, defaultApiName = 'predict'): string {
  const parsed = new URL(spaceUrl);
  const cleanPath = parsed.pathname.replace(/\/+$/, '');
  if (cleanPath.includes('/gradio_api/call/') || cleanPath.startsWith('/call/')) {
    return `${parsed.origin}${cleanPath}`;
  }
  const apiName = defaultApiName.replace(/^\/+/, '') || 'predict';
  return `${parsed.origin}/gradio_api/call/${apiName}`;
}

/**
 * Parses a Gradio SSE completion stream and extracts an audio file URL,
 * enforcing strict HTTPS same-origin validation against the Space origin.
 */
export function parseGradioSseAudioUrl(sseBody: string, spaceOrigin: string): string | null {
  const lines = sseBody.split(/\r?\n/);
  let currentEvent = '';
  let completePayload: unknown = null;

  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line) continue;
    if (line.startsWith('event:')) {
      currentEvent = line.slice(6).trim().toLowerCase();
    } else if (line.startsWith('data:') && currentEvent === 'complete') {
      const jsonStr = line.slice(5).trim();
      try {
        completePayload = JSON.parse(jsonStr);
      } catch {
        // Keep scanning in case a later complete event is valid
      }
    }
  }

  if (!Array.isArray(completePayload) || completePayload.length === 0) {
    return null;
  }

  const originParsed = new URL(spaceOrigin);
  for (const item of completePayload) {
    let candidate = '';
    if (typeof item === 'string') {
      candidate = item.trim();
    } else if (item && typeof item === 'object') {
      const obj = item as { url?: unknown; path?: unknown };
      if (typeof obj.url === 'string' && obj.url.trim()) {
        candidate = obj.url.trim();
      } else if (typeof obj.path === 'string' && obj.path.trim()) {
        const encoded = encodeURIComponent(obj.path.trim());
        candidate = `${originParsed.origin}/gradio_api/file=${encoded}`;
      }
    }

    if (!candidate) continue;
    try {
      const resolved = new URL(candidate, originParsed.origin);
      if (resolved.protocol === 'https:' && resolved.origin === originParsed.origin) {
        return resolved.toString();
      }
    } catch {
      // Ignore malformed candidate URLs
    }
  }

  return null;
}

/**
 * Normalizes a Hugging Face Space Hub URL (https://huggingface.co/spaces/<owner>/<space>)
 * into its live runtime host (https://<owner>-<space>.hf.space).
 */
export function normalizeHuggingFaceEndpointUrl(rawUrl: string): string {
  const parsed = new URL(rawUrl.trim());
  const host = parsed.hostname.toLowerCase();
  if (host === 'huggingface.co' || host === 'www.huggingface.co') {
    const parts = parsed.pathname.split('/').filter(Boolean);
    if (parts[0] === 'spaces' && parts[1] && parts[2]) {
      const slug = `${parts[1]}-${parts[2]}`
        .toLowerCase()
        .replace(/[_.]/g, '-')
        .replace(/[^a-z0-9-]/g, '');
      if (slug) {
        return `https://${slug}.hf.space`;
      }
    }
  }
  return parsed.toString();
}

/**
 * Picks the best text-to-speech endpoint name from a Gradio /gradio_api/info payload.
 */
export function pickGradioEndpointName(info: unknown): string {
  if (!info || typeof info !== 'object') return 'predict';
  const named = (info as { named_endpoints?: Record<string, unknown> }).named_endpoints;
  if (!named || typeof named !== 'object') return 'predict';
  const keys = Object.keys(named);
  if (keys.length === 0) return 'predict';

  const preferred = keys.find((k) => /predict|tts|speech|synth|voice|generate|speak/i.test(k));
  const chosen = preferred ?? keys[0];
  return chosen.replace(/^\/+/, '') || 'predict';
}


