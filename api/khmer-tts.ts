import net from 'node:net';
import type { IncomingMessage, ServerResponse } from 'node:http';
import {
  DEFAULT_KHMER_TTS_API_URL,
  KHMER_TTS_MODEL_ID,
  MAX_KHMER_TTS_CHARS,
  isHuggingFaceSpaceUrl,
  mapVoiceGenderToApiValue,
  normalizeHuggingFaceEndpointUrl,
  normalizeKhmerVoiceGender,
  parseGradioSseAudioUrl,
  pickGradioEndpointName,
  resolveGradioCallUrl,
  validateKhmerTtsInput,
  type KhmerVoiceGender,
} from '../src/utils/khmerTtsUtils.ts';

const MAX_REQUEST_BODY_BYTES = 8 * 1024; // 8 KB
const MAX_AUDIO_RESPONSE_BYTES = 10 * 1024 * 1024; // 10 MB
const UPSTREAM_TIMEOUT_MS = 45_000;

function sendJson(res: ServerResponse, statusCode: number, payload: Record<string, unknown>): void {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.end(JSON.stringify(payload));
}

function isBlockedHost(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/^\[|\]$/g, '');
  if (
    !host ||
    host === 'localhost' ||
    host.endsWith('.localhost') ||
    host.endsWith('.local') ||
    host.endsWith('.internal') ||
    host === 'metadata.google.internal'
  ) {
    return true;
  }
  if (net.isIP(host)) {
    if (
      host === '::1' ||
      host === '::' ||
      host.startsWith('127.') ||
      host.startsWith('10.') ||
      host.startsWith('169.254.') ||
      host.startsWith('192.168.') ||
      host.startsWith('fc') ||
      host.startsWith('fd')
    ) {
      return true;
    }
    if (host.startsWith('172.')) {
      const second = Number(host.split('.')[1]);
      if (second >= 16 && second <= 31) return true;
    }
  }
  return false;
}

function resolveHfEndpointUrl(): string {
  const custom = process.env.KHMER_TTS_API_URL?.trim();
  if (!custom) return DEFAULT_KHMER_TTS_API_URL;
  try {
    const normalized = normalizeHuggingFaceEndpointUrl(custom);
    const parsed = new URL(normalized);
    if (parsed.protocol !== 'https:' || isBlockedHost(parsed.hostname)) {
      return DEFAULT_KHMER_TTS_API_URL;
    }
    return parsed.toString();
  } catch {
    return DEFAULT_KHMER_TTS_API_URL;
  }
}

async function readJsonBody(req: IncomingMessage): Promise<Record<string, unknown>> {
  const preParsed = (req as IncomingMessage & { body?: unknown }).body;
  if (preParsed && typeof preParsed === 'object' && !Buffer.isBuffer(preParsed)) {
    return preParsed as Record<string, unknown>;
  }

  return new Promise((resolve, reject) => {
    const chunks: Buffer[] = [];
    let total = 0;

    req.on('data', (chunk: Buffer) => {
      total += chunk.length;
      if (total > MAX_REQUEST_BODY_BYTES) {
        reject(Object.assign(new Error('Payload too large'), { statusCode: 413 }));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });

    req.on('error', () => {
      reject(Object.assign(new Error('Invalid request stream'), { statusCode: 400 }));
    });

    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8').trim();
      if (!raw) {
        resolve({});
        return;
      }
      try {
        const parsed = JSON.parse(raw);
        if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
          resolve(parsed as Record<string, unknown>);
        } else {
          reject(Object.assign(new Error('Expected JSON object body'), { statusCode: 400 }));
        }
      } catch {
        reject(Object.assign(new Error('Malformed JSON payload'), { statusCode: 400 }));
      }
    });
  });
}

async function callDirectTtsEndpoint(
  endpointUrl: string,
  text: string,
  voice: KhmerVoiceGender,
  hfToken: string,
): Promise<Response> {
  const parsed = new URL(endpointUrl);
  const isHfInferenceRouter =
    parsed.hostname === 'router.huggingface.co' ||
    parsed.hostname.endsWith('.endpoints.huggingface.cloud');

  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    Accept: '*/*',
  };
  if (isHfInferenceRouter) {
    headers['x-wait-for-model'] = 'true';
  }
  if (hfToken) {
    headers.Authorization = `Bearer ${hfToken}`;
  }

  const payload = isHfInferenceRouter
    ? { inputs: text }
    : {
        text,
        voice: mapVoiceGenderToApiValue(voice),
      };

  return fetch(endpointUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify(payload),
    signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
  });
}

async function callHuggingFaceGradioSpace(
  spaceUrl: string,
  text: string,
  hfToken: string,
): Promise<Response> {
  const parsedSpace = new URL(spaceUrl);
  const authHeaders: Record<string, string> = {};
  if (hfToken) {
    authHeaders.Authorization = `Bearer ${hfToken}`;
  }

  let defaultApiName = 'predict';
  const cleanPath = parsedSpace.pathname.replace(/\/+$/, '');
  if (!cleanPath.includes('/gradio_api/call/') && !cleanPath.startsWith('/call/')) {
    try {
      const infoRes = await fetch(`${parsedSpace.origin}/gradio_api/info`, {
        method: 'GET',
        headers: authHeaders,
        signal: AbortSignal.timeout(8_000),
      });
      if (infoRes.ok) {
        const infoJson = await infoRes.json();
        defaultApiName = pickGradioEndpointName(infoJson);
      }
    } catch {
      // Fall back to default 'predict' endpoint
    }
  }

  const callUrl = resolveGradioCallUrl(spaceUrl, defaultApiName);

  const submitRes = await fetch(callUrl, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...authHeaders,
    },
    body: JSON.stringify({ data: [text] }),
    signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
  });

  if (!submitRes.ok) {
    return submitRes;
  }

  const submitJson = (await submitRes.json()) as { event_id?: unknown };
  const eventId = typeof submitJson.event_id === 'string' ? submitJson.event_id.trim() : '';
  if (!eventId || !/^[a-zA-Z0-9_-]{4,128}$/.test(eventId)) {
    return new Response(
      JSON.stringify({ error: 'Hugging Face Space did not return a valid Gradio event ID.' }),
      { status: 502, headers: { 'Content-Type': 'application/json' } },
    );
  }

  const sseRes = await fetch(`${callUrl}/${encodeURIComponent(eventId)}`, {
    method: 'GET',
    headers: {
      Accept: 'text/event-stream',
      ...authHeaders,
    },
    signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
  });

  if (!sseRes.ok) {
    return sseRes;
  }

  const sseBody = await sseRes.text();
  const audioUrl = parseGradioSseAudioUrl(sseBody, parsedSpace.origin);
  if (!audioUrl) {
    return new Response(
      JSON.stringify({ error: 'Hugging Face Space completed without a downloadable audio clip.' }),
      { status: 502, headers: { 'Content-Type': 'application/json' } },
    );
  }

  return fetch(audioUrl, {
    method: 'GET',
    headers: authHeaders,
    signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
  });
}

export default async function handler(req: IncomingMessage, res: ServerResponse): Promise<void> {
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
  const validation = validateKhmerTtsInput(rawText);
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

  const voice = normalizeKhmerVoiceGender(body.voice);
  const rawToken = (process.env.HF_TOKEN || process.env.HUGGINGFACE_API_KEY || '').trim();
  const hfToken = rawToken.replace(/^Bearer\s+/i, '').trim();
  const endpointUrl = resolveHfEndpointUrl();
  const trimmedText = rawText.trim();

  try {
    let upstream = isHuggingFaceSpaceUrl(endpointUrl)
      ? await callHuggingFaceGradioSpace(endpointUrl, trimmedText, hfToken)
      : await callDirectTtsEndpoint(endpointUrl, trimmedText, voice, hfToken);

    // Retry once briefly if Hugging Face returns 503 while Space/model wakes up
    if (upstream.status === 503 && !isHuggingFaceSpaceUrl(endpointUrl)) {
      let estimatedTime = 0;
      try {
        const loadingInfo = (await upstream.clone().json()) as { estimated_time?: unknown };
        if (typeof loadingInfo.estimated_time === 'number' && loadingInfo.estimated_time > 0) {
          estimatedTime = Math.ceil(loadingInfo.estimated_time);
        }
      } catch {
        // Ignore parse failure
      }

      if (estimatedTime > 0 && estimatedTime <= 6) {
        await new Promise((r) => setTimeout(r, Math.min(estimatedTime * 1000, 4000)));
        upstream = await callDirectTtsEndpoint(endpointUrl, trimmedText, voice, hfToken);
      }
    }

    const contentType = (upstream.headers.get('content-type') || '').toLowerCase();

    if (!upstream.ok) {
      const hfHeaderError = upstream.headers.get('x-error-message')?.trim();
      let detail = hfHeaderError || `Voice service returned status ${upstream.status}.`;
      let estimatedTime: number | undefined;

      if (contentType.includes('application/json')) {
        try {
          const errJson = (await upstream.json()) as {
            error?: unknown;
            message?: unknown;
            detail?: unknown;
            estimated_time?: unknown;
          };
          if (typeof errJson.error === 'string' && errJson.error.trim()) {
            detail = errJson.error.trim();
          } else if (typeof errJson.detail === 'string' && errJson.detail.trim()) {
            detail = errJson.detail.trim();
          } else if (Array.isArray(errJson.detail) && errJson.detail.length > 0) {
            const first = errJson.detail[0] as { msg?: unknown };
            if (typeof first?.msg === 'string' && first.msg.trim()) {
              detail = first.msg.trim();
            }
          } else if (typeof errJson.message === 'string' && errJson.message.trim()) {
            detail = errJson.message.trim();
          }
          if (typeof errJson.estimated_time === 'number') {
            estimatedTime = Math.ceil(errJson.estimated_time);
          }
        } catch {
          // Ignore malformed error JSON
        }
      } else if (contentType.includes('text/plain')) {
        try {
          const textBody = (await upstream.text()).trim();
          if (textBody && !textBody.startsWith('<')) {
            detail = textBody.slice(0, 220);
          }
        } catch {
          // Ignore unreadable body
        }
      }

      if (upstream.status === 401 || upstream.status === 403) {
        sendJson(res, 502, {
          code: 'HF_AUTH_ERROR',
          upstreamStatus: upstream.status,
          detail: detail.startsWith('Voice service returned status')
            ? `Hugging Face authentication failed (HTTP ${upstream.status}). Verify HF_TOKEN has access to the Khmer TTS Space.`
            : `Hugging Face authentication error (${upstream.status}): ${detail}`,
        });
        return;
      }

      if (upstream.status === 503) {
        sendJson(res, 503, {
          code: 'MODEL_LOADING',
          estimatedTime: estimatedTime ?? 20,
          detail,
        });
        return;
      }

      if (upstream.status === 404 || upstream.status === 410) {
        sendJson(res, 502, {
          code: 'MODEL_UNAVAILABLE',
          detail:
            'The Khmer TTS Space endpoint returned 404. If the Space is private, verify HF_TOKEN is configured with read access.',
        });
        return;
      }

      sendJson(res, upstream.status >= 500 ? 502 : upstream.status, {
        code: 'UPSTREAM_ERROR',
        detail,
      });
      return;
    }

    // Handle JSON-wrapped base64 audio (some custom HF endpoints return JSON)
    if (contentType.includes('application/json')) {
      const json = (await upstream.json()) as {
        audio?: unknown;
        blob?: unknown;
        content_type?: unknown;
      };
      const base64Audio =
        typeof json.audio === 'string'
          ? json.audio
          : typeof json.blob === 'string'
            ? json.blob
            : '';

      if (!base64Audio) {
        sendJson(res, 502, {
          code: 'INVALID_AUDIO_RESPONSE',
          detail: 'Hugging Face returned an unexpected response without audio data.',
        });
        return;
      }

      const cleanedB64 = base64Audio.replace(/^data:audio\/[a-z0-9.+-]+;base64,/i, '');
      const audioBuffer = Buffer.from(cleanedB64, 'base64');
      if (audioBuffer.length === 0 || audioBuffer.length > MAX_AUDIO_RESPONSE_BYTES) {
        sendJson(res, 502, {
          code: 'INVALID_AUDIO_SIZE',
          detail: 'Generated audio exceeded safe size bounds.',
        });
        return;
      }

      const outMime =
        typeof json.content_type === 'string' && json.content_type.startsWith('audio/')
          ? json.content_type
          : 'audio/wav';

      res.statusCode = 200;
      res.setHeader('Content-Type', outMime);
      res.setHeader('Content-Length', String(audioBuffer.length));
      res.setHeader('Cache-Control', 'no-store');
      res.setHeader('X-Content-Type-Options', 'nosniff');
      res.setHeader('X-TTS-Model', KHMER_TTS_MODEL_ID);
      res.end(audioBuffer);
      return;
    }

    // Stream/collect binary audio response from Hugging Face Inference API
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
      : 'audio/flac';

    res.statusCode = 200;
    res.setHeader('Content-Type', outMime);
    res.setHeader('Content-Length', String(audioBuffer.length));
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-TTS-Model', KHMER_TTS_MODEL_ID);
    res.end(audioBuffer);
  } catch (err) {
    const isTimeout = err instanceof Error && err.name === 'TimeoutError';
    sendJson(res, isTimeout ? 504 : 502, {
      code: isTimeout ? 'UPSTREAM_TIMEOUT' : 'UPSTREAM_UNREACHABLE',
      detail: isTimeout
        ? 'Voice generation timed out while waiting for Hugging Face. Please try a shorter phrase or retry.'
        : 'Could not reach Hugging Face voice service. Please try again.',
    });
  }
}
