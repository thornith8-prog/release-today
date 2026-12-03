const CORP_BLOCKED_HOSTS = [
  'postkhmer.com',
  'thmeythmey.com',
];

const MAX_CACHE_ENTRIES = 400;
const loadedImageUrls = new Set<string>();
const failedImageUrls = new Set<string>();

export function markImageLoaded(url: string): void {
  if (!url) return;
  failedImageUrls.delete(url);
  if (loadedImageUrls.size >= MAX_CACHE_ENTRIES) {
    const first = loadedImageUrls.values().next().value;
    if (first) loadedImageUrls.delete(first);
  }
  loadedImageUrls.add(url);
}

export function hasLoadedImage(url: string): boolean {
  return Boolean(url) && loadedImageUrls.has(url);
}

export function markImageFailed(url: string): void {
  if (!url) return;
  if (failedImageUrls.size >= MAX_CACHE_ENTRIES) {
    const first = failedImageUrls.values().next().value;
    if (first) failedImageUrls.delete(first);
  }
  failedImageUrls.add(url);
}

export function hasFailedImage(url: string): boolean {
  return Boolean(url) && failedImageUrls.has(url);
}

export function clearFailedImages(): void {
  failedImageUrls.clear();
}

export function isValidImageHttpUrl(raw: string): boolean {
  const trimmed = raw.trim();
  if (!trimmed) return false;
  try {
    const parsed = new URL(trimmed);
    return parsed.protocol === 'http:' || parsed.protocol === 'https:';
  } catch {
    return false;
  }
}

export function shouldPreferImageProxy(rawUrl: string): boolean {
  try {
    const host = new URL(rawUrl).hostname.toLowerCase();
    return CORP_BLOCKED_HOSTS.some(
      (blocked) => host === blocked || host.endsWith(`.${blocked}`),
    );
  } catch {
    return false;
  }
}

export function buildImageProxyUrl(rawUrl: string): string {
  return `/api/image?url=${encodeURIComponent(rawUrl)}`;
}

/**
 * Downscales known CDN URLs that support width path segments (e.g. RFI w:1280 -> w:480)
 * and routes known CORP-blocking publishers through the cached /api/image proxy.
 */
export function resolveInitialImageSrc(rawUrl: string): string {
  const trimmed = rawUrl.trim();
  if (!isValidImageHttpUrl(trimmed)) return '';

  // Optimize oversized RFI thumbnails (w:1280 -> w:480) directly at their CDN
  let optimized = trimmed;
  if (/^https:\/\/s\.rfi\.fr\/media\/display\/.+\/w:1280\//i.test(optimized)) {
    optimized = optimized.replace(/\/w:1280\//i, '/w:480/');
  }

  if (shouldPreferImageProxy(optimized)) {
    return buildImageProxyUrl(optimized);
  }
  return optimized;
}

/**
 * Returns the fallback source to try if the initial image fails (e.g. hotlink/CORP block),
 * or null if we already tried the proxy.
 */
export function resolveFallbackImageSrc(rawUrl: string, currentSrc: string): string | null {
  const trimmed = rawUrl.trim();
  if (!isValidImageHttpUrl(trimmed)) return null;
  if (currentSrc.startsWith('/api/image?')) return null;
  return buildImageProxyUrl(trimmed);
}
