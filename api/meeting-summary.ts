import type { IncomingMessage, ServerResponse } from 'node:http';

const DEFAULT_MEETING_SUMMARY_API_URL =
  'https://thornith-khmer-to-speech.hf.space/api/summary';
const MAX_BODY_BYTES = 256 * 1024; // 256 KB JSON cap
const MAX_TEXT_CHARS = 100_000;
const REQUEST_TIMEOUT_MS = process.env.VERCEL === '1' ? 28_000 : 90_000;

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

function resolveSummaryApiUrl(): string {
  const raw = (process.env.MEETING_SUMMARY_API_URL || '').trim();
  if (!raw) return DEFAULT_MEETING_SUMMARY_API_URL;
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
  return DEFAULT_MEETING_SUMMARY_API_URL;
}

class PayloadTooLargeError extends Error {
  constructor() {
    super('Transcript text exceeds the maximum allowed summary size.');
    this.name = 'PayloadTooLargeError';
  }
}

async function readRequestJson(
  req: IncomingMessage & { body?: unknown },
): Promise<Record<string, unknown>> {
  if (req.body && typeof req.body === 'object' && !Buffer.isBuffer(req.body)) {
    return req.body as Record<string, unknown>;
  }

  let rawText = '';
  if (Buffer.isBuffer(req.body)) {
    if (req.body.length > MAX_BODY_BYTES) throw new PayloadTooLargeError();
    rawText = req.body.toString('utf8');
  } else if (typeof req.body === 'string') {
    if (Buffer.byteLength(req.body, 'utf8') > MAX_BODY_BYTES) {
      throw new PayloadTooLargeError();
    }
    rawText = req.body;
  } else {
    const buf = await new Promise<Buffer>((resolve, reject) => {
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
        const part = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
        total += part.length;
        if (total > MAX_BODY_BYTES) {
          req.resume();
          finish(new PayloadTooLargeError());
          return;
        }
        chunks.push(part);
      });
      req.on('end', () => finish());
      req.on('error', (err) => finish(err));
    });
    rawText = buf.toString('utf8');
  }

  if (!rawText.trim()) return {};
  const parsed = JSON.parse(rawText);
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
    return {};
  }
  return parsed as Record<string, unknown>;
}

function isLikelyHtml(text: string): boolean {
  const trimmed = text.trim().toLowerCase();
  return (
    trimmed.startsWith('<!doctype html') ||
    trimmed.startsWith('<html') ||
    trimmed.includes('</html>')
  );
}

function extractSummaryFromPayload(payload: unknown): string | null {
  if (typeof payload === 'string') {
    const trimmed = payload.trim();
    return trimmed && !isLikelyHtml(trimmed) ? trimmed : null;
  }
  if (Array.isArray(payload)) {
    const parts = payload
      .map((item) => extractSummaryFromPayload(item))
      .filter((item): item is string => Boolean(item));
    return parts.length > 0 ? parts.join('\n').trim() : null;
  }
  if (payload && typeof payload === 'object') {
    const obj = payload as Record<string, unknown>;
    const candidateKeys = [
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
    for (const key of candidateKeys) {
      if (key in obj && obj[key] !== undefined && obj[key] !== null) {
        const extracted = extractSummaryFromPayload(obj[key]);
        if (extracted) return extracted;
      }
    }
  }
  return null;
}

function extractSummaryFromSse(raw: string): string | null {
  const lines = raw.split(/\r?\n/);
  const parts: string[] = [];
  for (const line of lines) {
    if (!line.startsWith('data:')) continue;
    const data = line.slice(5).trim();
    if (!data || data === '[DONE]') continue;
    try {
      const parsed = JSON.parse(data);
      const extracted = extractSummaryFromPayload(parsed);
      if (extracted) parts.push(extracted);
    } catch {
      parts.push(data);
    }
  }
  return parts.length > 0 ? parts.join('').trim() : null;
}

function parseUpstreamSummary(rawText: string, contentType: string): string | null {
  const trimmed = rawText.trim();
  if (!trimmed || isLikelyHtml(trimmed)) return null;

  if (contentType.includes('text/event-stream')) {
    return extractSummaryFromSse(trimmed);
  }

  if (
    contentType.includes('application/json') ||
    trimmed.startsWith('{') ||
    trimmed.startsWith('[') ||
    (trimmed.startsWith('"') && trimmed.endsWith('"'))
  ) {
    try {
      const parsed = JSON.parse(trimmed);
      const extracted = extractSummaryFromPayload(parsed);
      if (extracted) return extracted;
    } catch {
      // Fall through to plain text check
    }
  }

  return trimmed;
}

function detectExpectedJsonFieldFrom422(rawBody: string): string | null {
  try {
    const parsed = JSON.parse(rawBody) as {
      detail?: Array<{ loc?: unknown[]; msg?: string }>;
    };
    if (!Array.isArray(parsed.detail)) return null;
    for (const item of parsed.detail) {
      if (!Array.isArray(item.loc) || item.loc.length < 2) continue;
      if (item.loc[0] !== 'body' && item.loc[0] !== 'query') continue;
      const fieldName = String(item.loc[1] ?? '').trim();
      if (
        fieldName &&
        fieldName !== 'text' &&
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

async function postSummaryToHuggingFace(
  endpointUrl: string,
  payload: Record<string, string>,
  token: string,
  signal: AbortSignal,
): Promise<Response> {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json; charset=utf-8',
    Accept: 'application/json, text/plain, text/event-stream, */*',
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  return await fetch(endpointUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify(payload),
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

  let bodyObj: Record<string, unknown>;
  try {
    bodyObj = await readRequestJson(req);
  } catch (err) {
    if (err instanceof PayloadTooLargeError) {
      sendJson(res, 413, {
        error: err.message,
        code: 'TEXT_TOO_LARGE',
      });
      return;
    }
    sendJson(res, 400, {
      error: 'Invalid JSON request body.',
      code: 'INVALID_JSON',
    });
    return;
  }

  const rawText =
    typeof bodyObj.text === 'string'
      ? bodyObj.text.trim()
      : typeof bodyObj.transcript === 'string'
        ? bodyObj.transcript.trim()
        : typeof bodyObj.content === 'string'
          ? bodyObj.content.trim()
          : '';

  if (!rawText) {
    sendJson(res, 400, {
      error: 'Transcript text is required to generate a summary.',
      code: 'EMPTY_TEXT',
    });
    return;
  }

  if (rawText.length > MAX_TEXT_CHARS) {
    sendJson(res, 413, {
      error: 'Transcript text is too long to summarize at once.',
      code: 'TEXT_TOO_LARGE',
    });
    return;
  }

  const endpointUrl = resolveSummaryApiUrl();
  const hfToken = getServerHfToken();
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);

  try {
    let upstream = await postSummaryToHuggingFace(
      endpointUrl,
      { text: rawText },
      hfToken,
      controller.signal,
    );

    let upstreamContentType = (
      upstream.headers.get('content-type') || ''
    ).toLowerCase();
    let rawResponseText = await upstream.text();

    // Auto-adapt if FastAPI expects a different field name (e.g. `transcript`, `content`, `input`)
    if (upstream.status === 422) {
      const expectedField = detectExpectedJsonFieldFrom422(rawResponseText);
      if (expectedField) {
        upstream = await postSummaryToHuggingFace(
          endpointUrl,
          { [expectedField]: rawText },
          hfToken,
          controller.signal,
        );
        upstreamContentType = (
          upstream.headers.get('content-type') || ''
        ).toLowerCase();
        rawResponseText = await upstream.text();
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
            'The meeting summary service requires a valid server-side HF_TOKEN for the Hugging Face Space.',
          code: 'MEETING_AUTH_REQUIRED',
        });
        return;
      }

      if (upstream.status === 503) {
        sendJson(res, 503, {
          error:
            'The meeting summary service is waking up. Please try again in a few seconds.',
          code: 'SERVICE_WAKING_UP',
        });
        return;
      }

      let upstreamMessage =
        'Could not summarize the meeting transcript right now. Please try again.';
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

      sendJson(
        res,
        upstream.status >= 400 && upstream.status < 600 ? upstream.status : 502,
        {
          error: upstreamMessage,
          code: 'UPSTREAM_ERROR',
        },
      );
      return;
    }

    const summaryText = parseUpstreamSummary(rawResponseText, upstreamContentType);
    if (!summaryText) {
      sendJson(res, 200, {
        summary: '',
        empty: true,
      });
      return;
    }

    sendJson(res, 200, {
      summary: summaryText,
    });
  } catch (err) {
    const isAbort = err instanceof Error && err.name === 'AbortError';
    sendJson(res, isAbort ? 504 : 502, {
      error: isAbort
        ? 'Meeting summary timed out. Please try again in a moment.'
        : 'Could not reach the meeting summary service right now.',
      code: isAbort ? 'TIMEOUT' : 'NETWORK_ERROR',
    });
  } finally {
    clearTimeout(timeoutId);
  }
}
