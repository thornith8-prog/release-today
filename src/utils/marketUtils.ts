import type {
  CryptoPriceItem,
  ExchangeRateItem,
  GoldPriceItem,
  MarketNewsArticle,
} from '../types/models';

export interface HistoryPoint {
  timestamp: number;
  label: string;
  value: number;
}

export function formatUsd(value: number | null | undefined): string {
  if (value === null || value === undefined || !Number.isFinite(value)) return '—';
  const abs = Math.abs(value);
  const maxFrac = abs >= 1000 ? 2 : abs >= 1 ? 2 : abs >= 0.01 ? 4 : 6;
  const minFrac = abs >= 1 ? 2 : maxFrac;
  return new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
    minimumFractionDigits: minFrac,
    maximumFractionDigits: maxFrac,
  }).format(value);
}

export function formatCurrencyAmount(
  value: number | null | undefined,
  currency?: string,
): string {
  if (value === null || value === undefined || !Number.isFinite(value)) return '—';
  const code = (currency ?? 'USD').trim().toUpperCase();
  if (code === 'KHR') {
    return `${new Intl.NumberFormat('en-US', {
      maximumFractionDigits: 0,
    }).format(value)} ៛`;
  }
  if (code === 'USD') {
    return formatUsd(value);
  }
  try {
    return new Intl.NumberFormat('en-US', {
      style: 'currency',
      currency: code,
      maximumFractionDigits: value >= 100 ? 2 : 4,
    }).format(value);
  } catch {
    return `${new Intl.NumberFormat('en-US', {
      maximumFractionDigits: value >= 100 ? 2 : 4,
    }).format(value)} ${code}`;
  }
}

export function formatKhr(value: number | null | undefined): string {
  if (value === null || value === undefined || !Number.isFinite(value)) return '—';
  return `${new Intl.NumberFormat('en-US', {
    maximumFractionDigits: value >= 100 ? 0 : 2,
  }).format(value)} ៛`;
}

export function formatRate(value: number | null | undefined): string {
  if (value === null || value === undefined || !Number.isFinite(value)) return '—';
  const abs = Math.abs(value);
  const maxFrac = abs >= 100 ? 2 : abs >= 1 ? 4 : 6;
  return new Intl.NumberFormat('en-US', {
    minimumFractionDigits: abs >= 100 ? 2 : 2,
    maximumFractionDigits: maxFrac,
  }).format(value);
}

export function formatCompactUsd(value: number | null | undefined): string {
  if (value === null || value === undefined || !Number.isFinite(value)) return '—';
  return new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
    notation: 'compact',
    maximumFractionDigits: 2,
  }).format(value);
}

export function formatSignedPercent(value: number | null | undefined): string {
  if (value === null || value === undefined || !Number.isFinite(value)) return '—';
  const sign = value > 0 ? '+' : '';
  return `${sign}${value.toFixed(2)}%`;
}

export function formatSourceLabel(raw?: string): string {
  if (!raw) return '';
  return raw
    .replace(/_public$/i, '')
    .replace(/[_-]+/g, ' ')
    .trim()
    .replace(/\b\w/g, (c) => c.toUpperCase());
}

export function formatMarketTimestamp(
  raw?: string,
  locale: 'en' | 'km' = 'en',
): string {
  if (!raw) return '';
  const date = new Date(raw);
  if (Number.isNaN(date.getTime())) return '';
  try {
    return new Intl.DateTimeFormat(locale === 'km' ? 'km-KH' : 'en-US', {
      month: 'short',
      day: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    }).format(date);
  } catch {
    return date.toLocaleString();
  }
}

export function formatMarketDateShort(
  raw?: string,
  locale: 'en' | 'km' = 'en',
): string {
  if (!raw) return '';
  const date = new Date(raw);
  if (Number.isNaN(date.getTime())) return '';
  try {
    return new Intl.DateTimeFormat(locale === 'km' ? 'km-KH' : 'en-US', {
      month: 'short',
      day: 'numeric',
      year: 'numeric',
    }).format(date);
  } catch {
    return date.toLocaleDateString();
  }
}

export function getLatestTimestamp(
  timestamps: Array<string | undefined>,
): string | undefined {
  let best: { raw: string; ms: number } | null = null;
  for (const raw of timestamps) {
    if (!raw) continue;
    const ms = new Date(raw).getTime();
    if (Number.isNaN(ms)) continue;
    if (!best || ms > best.ms) {
      best = { raw, ms };
    }
  }
  return best?.raw;
}

export function buildGoldHistorySeries(items: GoldPriceItem[]): HistoryPoint[] {
  const points: HistoryPoint[] = [];
  for (const item of items) {
    const val = item.spotPrice ?? item.sellPrice ?? item.buyPrice ?? item.pricePerGramUsd;
    if (val === null) continue;
    const rawTime = item.quotedAt ?? item.scrapedAt;
    const ts = new Date(rawTime).getTime();
    if (Number.isNaN(ts)) continue;
    points.push({
      timestamp: ts,
      label: formatMarketTimestamp(rawTime),
      value: val,
    });
  }
  return points.sort((a, b) => a.timestamp - b.timestamp);
}

export function buildCryptoHistorySeries(items: CryptoPriceItem[]): HistoryPoint[] {
  const points: HistoryPoint[] = [];
  for (const item of items) {
    if (item.priceUsd === null) continue;
    const rawTime = item.quotedAt ?? item.scrapedAt;
    const ts = new Date(rawTime).getTime();
    if (Number.isNaN(ts)) continue;
    points.push({
      timestamp: ts,
      label: formatMarketTimestamp(rawTime),
      value: item.priceUsd,
    });
  }
  return points.sort((a, b) => a.timestamp - b.timestamp);
}

export function buildExchangeRateHistorySeries(
  items: ExchangeRateItem[],
): HistoryPoint[] {
  const points: HistoryPoint[] = [];
  for (const item of items) {
    const val = item.midRate ?? item.sellRate ?? item.buyRate;
    if (val === null) continue;
    const rawTime = item.quotedAt ?? item.scrapedAt;
    const ts = new Date(rawTime).getTime();
    if (Number.isNaN(ts)) continue;
    points.push({
      timestamp: ts,
      label: formatMarketTimestamp(rawTime),
      value: val,
    });
  }
  return points.sort((a, b) => a.timestamp - b.timestamp);
}

export function sortCryptoByMarketCap(items: CryptoPriceItem[]): CryptoPriceItem[] {
  return [...items].sort((a, b) => {
    const aCap = a.marketCapUsd ?? -1;
    const bCap = b.marketCapUsd ?? -1;
    if (aCap !== bCap) return bCap - aCap;
    return a.symbol.localeCompare(b.symbol);
  });
}

export function mergeMarketNews(lists: MarketNewsArticle[][]): MarketNewsArticle[] {
  const seen = new Set<string>();
  const merged: MarketNewsArticle[] = [];
  for (const list of lists) {
    for (const item of list) {
      const key = item.url?.trim() || `${item.marketKind}:${item.id ?? item.title}`;
      if (seen.has(key)) continue;
      seen.add(key);
      merged.push(item);
    }
  }
  return merged.sort((a, b) => {
    const aMs = new Date(a.publishedAt ?? a.scrapedAt ?? 0).getTime() || 0;
    const bMs = new Date(b.publishedAt ?? b.scrapedAt ?? 0).getTime() || 0;
    return bMs - aMs;
  });
}

export function getBestExchangeRate(item: ExchangeRateItem): number | null {
  return item.midRate ?? item.sellRate ?? item.buyRate;
}
