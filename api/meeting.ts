import type { IncomingMessage, ServerResponse } from 'node:http';

const DEFAULT_MEETING_API_URL =
  'https://thornith-khmer-to-speech.hf.space/api/meeting';
const MAX_UPLOAD_BYTES = 25 * 1024 * 1024; // 25 MB hard cap
const REQUEST_TIMEOUT_MS = process.env.VERCEL === '1' ? 28_000 : 120_000;

export const config = {
  api: {
    bodyParser: false,
  },
};

interface JsonResponse extends ServerResponse {
  status?: (code: number) => JsonResponse;
  json?: (body: unknown) => void;
}

function sendJson(res: JsonResponse, statusCode: number, body: unknown): void {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  if (typeof res.status === 'function' && typeof res.json === 'function') {
    res.status(statusCode).json?.(body);
    return;
  }
  res.statusCode = statusCode;
  res.end(JSON.stringify(body));
}

function getServerHfToken(): string {
  return (process.env.HF_TOKEN || process.env.KHMER_TTS_TOKEN || '').trim();
}

function resolveMeetingApiUrl(): string {
  const raw = (process.env.MEETING_API_URL || '').trim();
  if (!raw) return DEFAULT_MEETING_API_URL;
  try {
    const parsed = new URL(raw);
    if (
      parsed.protocol === 'https:' &&
      (parsed.hostname === 'thornith-khmer-to-speech.hf.space' ||
        parsed.hostname.endsWith('.hf.space'))
    ) {
      return parsed.toString();
    }
  } catch {
    // Fall back to default trusted Space endpoint
  }
  return DEFAULT_MEETING_API_URL;
}

class PayloadTooLargeError extends Error {
  constructor() {
    super('Uploaded voice recording exceeds the 25 MB limit.');
    this.name = 'PayloadTooLargeError';
  }
}

async function readRawBody(
  req: IncomingMessage & { body?: unknown },
): Promise<Buffer> {
  if (Buffer.isBuffer(req.body)) {
    if (req.body.length > MAX_UPLOAD_BYTES) throw new PayloadTooLargeError();
    return req.body;
  }
  if (typeof req.body === 'string') {
    const buf = Buffer.from(req.body, 'utf8');
    if (buf.length > MAX_UPLOAD_BYTES) throw new PayloadTooLargeError();
    return buf;
  }

  return await new Promise<Buffer>((resolve, reject) => {
    const chunks: Buffer[] = [];
    let total = 0;
    let settled = false;

    const finish = (err?: Error) => {
      if (settled) return;
      settled = true;
      if (err) reject(err);
      else resolve(Buffer.concat(chunks));
    };

    req.on('data', (chunk: Buffer | string) => {
      if (settled) return;
      const buf = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
      total += buf.length;
      if (total > MAX_UPLOAD_BYTES) {
        req.resume();
        finish(new PayloadTooLargeError());
        return;
      }
      chunks.push(buf);
    });
    req.on('end', () => finish());
    req.on('error', (err) => finish(err));
  });
}

function isLikelyHtml(text: string): boolean {
  const trimmed = text.trim().toLowerCase();
  return (
    trimmed.startsWith('<!doctype html') ||
    trimmed.startsWith('<html') ||
    trimmed.includes('</html>')
  );
}

function extractTextFromJsonPayload(payload: unknown): string | null {
  if (typeof payload === 'string') {
    const trimmed = payload.trim();
    return trimmed && !isLikelyHtml(trimmed) ? trimmed : null;
  }
  if (Array.isArray(payload)) {
    const parts = payload
      .map((item) => extractTextFromJsonPayload(item))
      .filter((item): item is string => Boolean(item));
    return parts.length > 0 ? parts.join(' ').trim() : null;
  }
  if (payload && typeof payload === 'object') {
    const obj = payload as Record<string, unknown>;
    const candidateKeys = [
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
    for (const key of candidateKeys) {
      if (key in obj && obj[key] !== undefined && obj[key] !== null) {
        const extracted = extractTextFromJsonPayload(obj[key]);
        if (extracted) return extracted;
      }
    }
  }
  return null;
}

function extractTextFromSse(raw: string): string | null {
  const lines = raw.split(/\r?\n/);
  const parts: string[] = [];
  for (const line of lines) {
    if (!line.startsWith('data:')) continue;
    const data = line.slice(5).trim();
    if (!data || data === '[DONE]') continue;
    try {
      const parsed = JSON.parse(data);
      const extracted = extractTextFromJsonPayload(parsed);
      if (extracted) parts.push(extracted);
    } catch {
      parts.push(data);
    }
  }
  return parts.length > 0 ? parts.join('').trim() : null;
}

function parseUpstreamTranscript(rawText: string, contentType: string): string | null {
  const trimmed = rawText.trim();
  if (!trimmed || isLikelyHtml(trimmed)) return null;

  if (contentType.includes('text/event-stream')) {
    return extractTextFromSse(trimmed);
  }

  if (
    contentType.includes('application/json') ||
    trimmed.startsWith('{') ||
    trimmed.startsWith('[') ||
    (trimmed.startsWith('"') && trimmed.endsWith('"'))
  ) {
    try {
      const parsed = JSON.parse(trimmed);
      const extracted = extractTextFromJsonPayload(parsed);
      if (extracted) return extracted;
    } catch {
      // Fall through to plain text check
    }
  }

  return trimmed;
}

function detectExpectedFieldNameFrom422(rawBody: string): string | null {
  try {
    const parsed = JSON.parse(rawBody) as {
      detail?: Array<{ loc?: unknown[]; msg?: string }>;
    };
    if (!Array.isArray(parsed.detail)) return null;
    for (const item of parsed.detail) {
      if (!Array.isArray(item.loc) || item.loc.length < 2) continue;
      if (item.loc[0] !== 'body') continue;
      const fieldName = String(item.loc[1] ?? '').trim();
      if (
        fieldName &&
        fieldName !== 'file' &&
        /^[a-zA-Z0-9_-]{1,32}$/.test(fieldName)
      ) {
        return fieldName;
      }
    }
  } catch {
    return null;
  }
  return null;
}

function rewriteMultipartFieldName(
  body: Buffer,
  fromName: string,
  toName: string,
): Buffer | null {
  const needle = Buffer.from(`name="${fromName}"`, 'utf8');
  const idx = body.indexOf(needle);
  if (idx === -1) return null;
  const replacement = Buffer.from(`name="${toName}"`, 'utf8');
  return Buffer.concat([
    body.subarray(0, idx),
    replacement,
    body.subarray(idx + needle.length),
  ]);
}

async function forwardToHuggingFace(
  endpointUrl: string,
  body: Buffer,
  contentType: string,
  token: string,
  signal: AbortSignal,
): Promise<Response> {
  const headers: Record<string, string> = {
    'Content-Type': contentType,
    Accept: 'application/json, text/plain, text/event-stream, */*',
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  return await fetch(endpointUrl, {
    method: 'POST',
    headers,
    body: new Uint8Array(body),
    signal,
  });
}

export default async function handler(
  req: IncomingMessage & { body?: unknown },
  res: JsonResponse,
): Promise<void> {
  if (req.method !== 'POST') {
    res.setHeader('Allow', 'POST');
    sendJson(res, 405, {
      error: 'Method not allowed.',
      code: 'METHOD_NOT_ALLOWED',
    });
    return;
  }

  const incomingContentType = String(req.headers['content-type'] || '').trim();
  const isMultipart =
    incomingContentType.toLowerCase().startsWith('multipart/form-data') &&
    incomingContentType.toLowerCase().includes('boundary=');

  if (!isMultipart) {
    sendJson(res, 400, {
      error: 'Voice upload must be sent as multipart/form-data with an audio file.',
      code: 'INVALID_CONTENT_TYPE',
    });
    return;
  }

  let bodyBuffer: Buffer;
  try {
    bodyBuffer = await readRawBody(req);
  } catch (err) {
    if (err instanceof PayloadTooLargeError) {
      sendJson(res, 413, {
        error: err.message,
        code: 'AUDIO_TOO_LARGE',
      });
      return;
    }
    sendJson(res, 400, {
      error: 'Could not read the uploaded voice recording.',
      code: 'READ_ERROR',
    });
    return;
  }

  if (bodyBuffer.length === 0) {
    sendJson(res, 400, {
      error: 'No audio data received.',
      code: 'EMPTY_AUDIO',
    });
    return;
  }

  const endpointUrl = resolveMeetingApiUrl();
  const hfToken = getServerHfToken();
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);

  try {
    let upstream = await forwardToHuggingFace(
      endpointUrl,
      bodyBuffer,
      incomingContentType,
      hfToken,
      controller.signal,
    );

    let upstreamContentType = (
      upstream.headers.get('content-type') || ''
    ).toLowerCase();
    let rawResponseText = await upstream.text();

    // Auto-adapt if FastAPI expects `audio` or `voice` instead of `file`
    if (upstream.status === 422) {
      const expectedField = detectExpectedFieldNameFrom422(rawResponseText);
      if (expectedField) {
        const rewritten = rewriteMultipartFieldName(
          bodyBuffer,
          'file',
          expectedField,
        );
        if (rewritten) {
          upstream = await forwardToHuggingFace(
            endpointUrl,
            rewritten,
            incomingContentType,
            hfToken,
            controller.signal,
          );
          upstreamContentType = (
            upstream.headers.get('content-type') || ''
          ).toLowerCase();
          rawResponseText = await upstream.text();
        }
      }
    }

    if (!upstream.ok) {
      if (
        upstream.status === 401 ||
        upstream.status === 403 ||
        (upstream.status === 404 && !hfToken)
      ) {
        sendJson(res, 503, {
          error:
            'The meeting transcription service requires a valid server-side HF_TOKEN for the private Hugging Face Space.',
          code: 'MEETING_AUTH_REQUIRED',
        });
        return;
      }

      if (upstream.status === 503) {
        sendJson(res, 503, {
          error:
            'The meeting transcription service is waking up. Please try again in a few seconds.',
          code: 'SERVICE_WAKING_UP',
        });
        return;
      }

      let upstreamMessage =
        'Could not transcribe the meeting audio right now. Please try again.';
      try {
        const parsedErr = JSON.parse(rawResponseText) as {
          detail?: unknown;
          error?: unknown;
          message?: unknown;
        };
        const candidate =
          typeof parsedErr.error === 'string'
            ? parsedErr.error
            : typeof parsedErr.message === 'string'
              ? parsedErr.message
              : typeof parsedErr.detail === 'string'
                ? parsedErr.detail
                : '';
        if (candidate && !isLikelyHtml(candidate)) {
          upstreamMessage = candidate.slice(0, 240);
        }
      } catch {
        // Keep safe generic error
      }

      sendJson(res, upstream.status >= 400 && upstream.status < 600 ? upstream.status : 502, {
        error: upstreamMessage,
        code: 'UPSTREAM_ERROR',
      });
      return;
    }

    const extractedText = parseUpstreamTranscript(
      rawResponseText,
      upstreamContentType,
    );

    if (!extractedText) {
      sendJson(res, 200, {
        text: '',
        empty: true,
      });
      return;
    }

    sendJson(res, 200, {
      text: extractedText,
    });
  } catch (err) {
    const isAbort = err instanceof Error && err.name === 'AbortError';
    sendJson(res, isAbort ? 504 : 502, {
      error: isAbort
        ? 'Meeting transcription timed out. Try a shorter clip or retry in a moment.'
        : 'Could not reach the meeting transcription service right now.',
      code: isAbort ? 'TIMEOUT' : 'NETWORK_ERROR',
    });
  } finally {
    clearTimeout(timeoutId);
  }
}
