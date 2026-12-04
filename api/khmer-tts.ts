import type { IncomingMessage, ServerResponse } from 'node:http';

const KHMER_TTS_API_URL = 'https://thornith-khmer-to-speech.hf.space/api/tts';
const MAX_KHMER_TTS_CHARS = 360; // ~40s speech limit
const MAX_REQUEST_BODY_BYTES = 8 * 1024; // 8 KB
const MAX_AUDIO_RESPONSE_BYTES = 10 * 1024 * 1024; // 10 MB
const UPSTREAM_TIMEOUT_MS = 26_000; // Safely within Vercel maxDuration: 30s

const KHMER_SCRIPT_REGEX = /[\u1780-\u17FF\u19E0-\u19FF]/;
const CONTROL_CHARS_REGEX = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g;

type VercelRequest = IncomingMessage & {
  body?: unknown;
};

function sendJson(res: ServerResponse, statusCode: number, payload: Record<string, unknown>): void {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.end(JSON.stringify(payload));
}

function sanitizeText(raw: string): string {
  return raw.replace(CONTROL_CHARS_REGEX, '').replace(/\r\n/g, '\n');
}

function validateInput(rawText: string): {
  valid: boolean;
  errorKey: 'fun_error_empty' | 'fun_error_too_long' | 'fun_error_khmer_required' | null;
} {
  const sanitized = sanitizeText(rawText);
  const trimmed = sanitized.trim();
  const charCount = Array.from(sanitized).length;

  if (!trimmed) return { valid: false, errorKey: 'fun_error_empty' };
  if (charCount > MAX_KHMER_TTS_CHARS) return { valid: false, errorKey: 'fun_error_too_long' };
  if (!KHMER_SCRIPT_REGEX.test(trimmed)) return { valid: false, errorKey: 'fun_error_khmer_required' };
  return { valid: true, errorKey: null };
}

function resolveApiVoice(raw: unknown): 'Girl' | 'Boy' {
  if (typeof raw !== 'string') return 'Girl';
  const normalized = raw.trim().toLowerCase();
  if (normalized === 'man' || normalized === 'boy' || normalized === 'male') {
    return 'Boy';
  }
  return 'Girl';
}

function parseJsonObjectString(raw: string): Record<string, unknown> {
  const trimmed = raw.trim();
  if (!trimmed) return {};
  let parsed: unknown;
  try {
    parsed = JSON.parse(trimmed);
  } catch {
    throw Object.assign(new Error('Malformed JSON payload'), { statusCode: 400 });
  }
  if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
    return parsed as Record<string, unknown>;
  }
  throw Object.assign(new Error('Expected JSON object body'), { statusCode: 400 });
}

async function readJsonBody(req: VercelRequest): Promise<Record<string, unknown>> {
  const preParsed = req.body;
  if (preParsed !== undefined && preParsed !== null) {
    if (Buffer.isBuffer(preParsed)) {
      if (preParsed.length > MAX_REQUEST_BODY_BYTES) {
        throw Object.assign(new Error('Payload too large'), { statusCode: 413 });
      }
      return parseJsonObjectString(preParsed.toString('utf8'));
    }
    if (typeof preParsed === 'string') {
      if (Buffer.byteLength(preParsed, 'utf8') > MAX_REQUEST_BODY_BYTES) {
        throw Object.assign(new Error('Payload too large'), { statusCode: 413 });
      }
      return parseJsonObjectString(preParsed);
    }
    if (typeof preParsed === 'object' && !Array.isArray(preParsed)) {
      return preParsed as Record<string, unknown>;
    }
    throw Object.assign(new Error('Expected JSON object body'), { statusCode: 400 });
  }

  const chunks: Buffer[] = [];
  let total = 0;
  try {
    for await (const chunk of req) {
      const buf = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
      total += buf.length;
      if (total > MAX_REQUEST_BODY_BYTES) {
        throw Object.assign(new Error('Payload too large'), { statusCode: 413 });
      }
      chunks.push(buf);
    }
  } catch (err) {
    if ((err as { statusCode?: number })?.statusCode) {
      throw err;
    }
    throw Object.assign(new Error('Invalid request stream'), { statusCode: 400 });
  }

  return parseJsonObjectString(Buffer.concat(chunks).toString('utf8'));
}

function getServerVoiceToken(): string {
  const raw = (process.env.HF_TOKEN || process.env.KHMER_TTS_TOKEN || '').trim();
  return raw.replace(/^Bearer\s+/i, '').trim();
}

async function requestTtsAudio(text: string, voice: 'Girl' | 'Boy', token: string): Promise<Response> {
  const headers: Record<string, string> = {
    Accept: '*/*',
    'Content-Type': 'application/json',
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), UPSTREAM_TIMEOUT_MS);
  try {
    return await fetch(KHMER_TTS_API_URL, {
      method: 'POST',
      headers,
      body: JSON.stringify({ text, voice }),
      signal: controller.signal,
    });
  } finally {
    clearTimeout(timer);
  }
}

export default async function handler(req: VercelRequest, res: ServerResponse): Promise<void> {
  const method = (req.method || 'GET').toUpperCase();
  if (method !== 'POST') {
    sendJson(res, 405, { code: 'METHOD_NOT_ALLOWED', detail: 'Method not allowed. Use POST.' });
    return;
  }

  let body: Record<string, unknown>;
  try {
    body = await readJsonBody(req);
  } catch (err) {
    const status = (err as { statusCode?: number }).statusCode || 400;
    sendJson(res, status, {
      code: status === 413 ? 'PAYLOAD_TOO_LARGE' : 'INVALID_BODY',
      detail: err instanceof Error ? err.message : 'Invalid request payload.',
    });
    return;
  }

  const rawText = typeof body.text === 'string' ? body.text : '';
  const validation = validateInput(rawText);
  if (!validation.valid) {
    sendJson(res, 400, {
      code: validation.errorKey || 'INVALID_INPUT',
      detail:
        validation.errorKey === 'fun_error_too_long'
          ? `Text exceeds the ${MAX_KHMER_TTS_CHARS}-character (~40s) limit.`
          : validation.errorKey === 'fun_error_khmer_required'
            ? 'Please enter Khmer text to generate voice audio.'
            : 'Please enter Khmer text.',
    });
    return;
  }

  const voice = resolveApiVoice(body.voice);
  const trimmedText = sanitizeText(rawText).trim();
  const token = getServerVoiceToken();

  try {
    const upstream = await requestTtsAudio(trimmedText, voice, token);
    const contentType = (upstream.headers.get('content-type') || '').toLowerCase();

    if (!upstream.ok) {
      let detail = `Voice service returned status ${upstream.status}.`;
      if (contentType.includes('application/json')) {
        try {
          const errJson = (await upstream.json()) as {
            error?: unknown;
            detail?: unknown;
            message?: unknown;
          };
          if (typeof errJson.detail === 'string' && errJson.detail.trim()) {
            detail = errJson.detail.trim();
          } else if (typeof errJson.error === 'string' && errJson.error.trim()) {
            detail = errJson.error.trim();
          } else if (typeof errJson.message === 'string' && errJson.message.trim()) {
            detail = errJson.message.trim();
          }
        } catch {
          // Ignore malformed error JSON
        }
      }

      if (upstream.status === 401 || upstream.status === 403 || upstream.status === 404) {
        sendJson(res, 502, {
          code: token ? 'VOICE_AUTH_ERROR' : 'VOICE_TOKEN_MISSING',
          detail: token
            ? `Private voice service rejected the server token (HTTP ${upstream.status}). Check that HF_TOKEN has Read access to the private Space.`
            : 'Missing HF_TOKEN server environment variable required to access the private voice service.',
        });
        return;
      }

      if (upstream.status === 503) {
        sendJson(res, 503, { code: 'SERVICE_WAKING_UP', detail });
        return;
      }

      sendJson(res, upstream.status >= 500 ? 502 : upstream.status, {
        code: 'UPSTREAM_ERROR',
        detail,
      });
      return;
    }

    const arrayBuf = await upstream.arrayBuffer();
    if (arrayBuf.byteLength === 0 || arrayBuf.byteLength > MAX_AUDIO_RESPONSE_BYTES) {
      sendJson(res, 502, {
        code: 'INVALID_AUDIO_SIZE',
        detail: 'Generated audio response was empty or exceeded safe size limits.',
      });
      return;
    }

    const audioBuffer = Buffer.from(arrayBuf);
    const outMime = contentType.startsWith('audio/')
      ? contentType.split(';')[0].trim()
      : 'audio/wav';

    res.statusCode = 200;
    res.setHeader('Content-Type', outMime);
    res.setHeader('Content-Length', String(audioBuffer.length));
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.end(audioBuffer);
  } catch (err) {
    const isTimeout =
      err instanceof Error && (err.name === 'AbortError' || err.name === 'TimeoutError');
    if (!res.headersSent) {
      sendJson(res, isTimeout ? 504 : 502, {
        code: isTimeout ? 'UPSTREAM_TIMEOUT' : 'UPSTREAM_UNREACHABLE',
        detail: isTimeout
          ? 'Voice generation timed out. Please try a shorter phrase or retry.'
          : 'Could not reach the Khmer voice service. Please try again.',
      });
    }
  }
}
