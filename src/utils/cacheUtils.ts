export interface CacheEnvelope<T> {
  v: 1;
  updatedAt: number;
  data: T;
}

export interface ParsedCacheEntry<T> {
  data: T;
  updatedAt: number;
  isFresh: boolean;
}

export function isCacheEntryFresh(
  updatedAtMs: number,
  ttlMs: number,
  nowMs: number = Date.now(),
): boolean {
  if (!Number.isFinite(updatedAtMs) || !Number.isFinite(ttlMs) || ttlMs <= 0) {
    return false;
  }
  const age = nowMs - updatedAtMs;
  return age >= 0 && age < ttlMs;
}

export function isCacheEntryUsable(
  updatedAtMs: number,
  maxAgeMs: number,
  nowMs: number = Date.now(),
): boolean {
  if (!Number.isFinite(updatedAtMs) || !Number.isFinite(maxAgeMs) || maxAgeMs <= 0) {
    return false;
  }
  const age = nowMs - updatedAtMs;
  return age >= 0 && age <= maxAgeMs;
}

export function serializeCacheEnvelope<T>(data: T, nowMs: number = Date.now()): string {
  const envelope: CacheEnvelope<T> = {
    v: 1,
    updatedAt: nowMs,
    data,
  };
  return JSON.stringify(envelope);
}

export function parseCacheEnvelope<T>(
  raw: string | null | undefined,
  options: {
    ttlMs: number;
    maxAgeMs: number;
    nowMs?: number;
    validate?: (data: unknown) => data is T;
  },
): ParsedCacheEntry<T> | null {
  if (!raw || typeof raw !== 'string') return null;
  const nowMs = options.nowMs ?? Date.now();
  try {
    const parsed = JSON.parse(raw) as Partial<CacheEnvelope<unknown>> | null;
    if (
      !parsed ||
      typeof parsed !== 'object' ||
      parsed.v !== 1 ||
      typeof parsed.updatedAt !== 'number' ||
      !('data' in parsed)
    ) {
      return null;
    }
    if (!isCacheEntryUsable(parsed.updatedAt, options.maxAgeMs, nowMs)) {
      return null;
    }
    if (options.validate && !options.validate(parsed.data)) {
      return null;
    }
    return {
      data: parsed.data as T,
      updatedAt: parsed.updatedAt,
      isFresh: isCacheEntryFresh(parsed.updatedAt, options.ttlMs, nowMs),
    };
  } catch {
    return null;
  }
}

/**
 * Returns true strictly for public, unauthenticated read-only API paths that are
 * safe to cache with short stale-while-revalidate lifetimes.
 * Never caches user-scoped, auth, profile, search, contact, or ad preference routes.
 */
export function isPublicCacheableApiPath(rawPath: string): boolean {
  if (!rawPath || typeof rawPath !== 'string') return false;
  const pathOnly = rawPath.split('?')[0]?.trim() ?? '';
  if (!pathOnly.startsWith('/') || pathOnly.includes('..') || pathOnly.includes('\\')) {
    return false;
  }
  const normalized = pathOnly.length > 1 ? pathOnly.replace(/\/+$/, '') : pathOnly;

  if (normalized === '/ads') return true;
  if (normalized === '/articles' || normalized.startsWith('/articles/')) return true;
  if (normalized === '/recommendations' || normalized.startsWith('/recommendations/')) return true;
  if (normalized === '/partners' || normalized.startsWith('/partners/')) return true;
  if (normalized === '/settings' || normalized.startsWith('/settings/')) return true;
  return false;
}
