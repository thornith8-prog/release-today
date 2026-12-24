export const DEFAULT_TELEGRAM_BOT_URL = 'https://bot.releasetoday.online';

export function isBotServiceComingSoonStatus(
  statusCode: number | null | undefined,
): boolean {
  return statusCode === 500 || statusCode === 502;
}

export function normalizeTelegramBotUrl(raw?: string | null): string {
  const cleaned = (raw ?? '').trim().replace(/^['"]|['"]$/g, '').trim();
  let candidate = cleaned || DEFAULT_TELEGRAM_BOT_URL;

  if (!/^https?:\/\//i.test(candidate)) {
    if (/^[a-z0-9.-]+\.[a-z]{2,}(?:\/.*)?$/i.test(candidate)) {
      candidate = `https://${candidate}`;
    } else {
      return DEFAULT_TELEGRAM_BOT_URL;
    }
  }

  try {
    const parsed = new URL(candidate.replace(/\/+$/, ''));
    if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
      return DEFAULT_TELEGRAM_BOT_URL;
    }
    const cleanPath = parsed.pathname
      .replace(/\/+$/, '')
      .replace(/\/v1(?:\/(?:status|join|leave))?$/i, '')
      .replace(/\/api\/bot(?:\/(?:status|join|leave))?$/i, '')
      .replace(/\/bot(?:\/(?:status|join|leave))?$/i, '');
    return `${parsed.origin}${cleanPath}`.replace(/\/+$/, '');
  } catch {
    return DEFAULT_TELEGRAM_BOT_URL;
  }
}

export function normalizeBotPath(
  raw: string | null | undefined,
  action: 'status' | 'join' | 'leave',
): string {
  const fallback = `/v1/${action}`;
  const cleaned = (raw ?? '').trim();
  if (!cleaned) return fallback;
  const withSlash = cleaned.startsWith('/') ? cleaned : `/${cleaned}`;
  const noTrailing = withSlash.replace(/\/+$/, '');
  if (!noTrailing || noTrailing === '/') return fallback;
  const lower = noTrailing.toLowerCase();
  if (lower === `/bot/${action}` || lower === `/api/bot/${action}` || lower === `/${action}`) {
    return fallback;
  }
  return noTrailing;
}
