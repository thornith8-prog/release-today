import assert from 'node:assert/strict';
import test from 'node:test';

import {
  isCacheEntryFresh,
  isCacheEntryUsable,
  isPublicCacheableApiPath,
  parseCacheEnvelope,
  serializeCacheEnvelope,
} from './cacheUtils.ts';

test('isCacheEntryFresh and isCacheEntryUsable validate TTL and maxAge bounds', () => {
  const now = 1_700_000_000_000;
  assert.equal(isCacheEntryFresh(now - 5_000, 60_000, now), true);
  assert.equal(isCacheEntryFresh(now - 60_000, 60_000, now), false);
  assert.equal(isCacheEntryFresh(now + 1_000, 60_000, now), false);
  assert.equal(isCacheEntryFresh(Number.NaN, 60_000, now), false);

  assert.equal(isCacheEntryUsable(now - 120_000, 300_000, now), true);
  assert.equal(isCacheEntryUsable(now - 300_000, 300_000, now), true);
  assert.equal(isCacheEntryUsable(now - 300_001, 300_000, now), false);
});

test('serializeCacheEnvelope + parseCacheEnvelope distinguish fresh, stale, expired, and invalid entries', () => {
  const createdAt = 1_700_000_000_000;
  const serialized = serializeCacheEnvelope(['headline-1', 'headline-2'], createdAt);

  const fresh = parseCacheEnvelope<string[]>(serialized, {
    ttlMs: 60_000,
    maxAgeMs: 300_000,
    nowMs: createdAt + 10_000,
    validate: (d): d is string[] => Array.isArray(d),
  });
  assert.ok(fresh);
  assert.deepEqual(fresh.data, ['headline-1', 'headline-2']);
  assert.equal(fresh.isFresh, true);

  const stale = parseCacheEnvelope<string[]>(serialized, {
    ttlMs: 60_000,
    maxAgeMs: 300_000,
    nowMs: createdAt + 120_000,
    validate: (d): d is string[] => Array.isArray(d),
  });
  assert.ok(stale);
  assert.equal(stale.isFresh, false);

  const expired = parseCacheEnvelope<string[]>(serialized, {
    ttlMs: 60_000,
    maxAgeMs: 300_000,
    nowMs: createdAt + 400_000,
  });
  assert.equal(expired, null);

  const failedValidation = parseCacheEnvelope<Record<string, unknown>>(serialized, {
    ttlMs: 60_000,
    maxAgeMs: 300_000,
    nowMs: createdAt + 1_000,
    validate: (d): d is Record<string, unknown> =>
      Boolean(d) && typeof d === 'object' && !Array.isArray(d),
  });
  assert.equal(failedValidation, null);

  assert.equal(
    parseCacheEnvelope('{broken-json', { ttlMs: 60_000, maxAgeMs: 300_000, nowMs: createdAt }),
    null,
  );
  assert.equal(
    parseCacheEnvelope(null, { ttlMs: 60_000, maxAgeMs: 300_000, nowMs: createdAt }),
    null,
  );
});

test('isPublicCacheableApiPath allows public feeds and rejects private/auth/mutating paths', () => {
  assert.equal(isPublicCacheableApiPath('/recommendations'), true);
  assert.equal(isPublicCacheableApiPath('/recommendations/?offset=0&limit=12'), true);
  assert.equal(isPublicCacheableApiPath('/partners?page=1&limit=6'), true);
  assert.equal(isPublicCacheableApiPath('/settings'), true);
  assert.equal(isPublicCacheableApiPath('/settings/about-us'), true);
  assert.equal(isPublicCacheableApiPath('/ads'), true);
  assert.equal(isPublicCacheableApiPath('/ads/'), true);

  // Private or dynamic endpoints MUST NEVER be cached
  assert.equal(isPublicCacheableApiPath('/ads/preference'), false);
  assert.equal(isPublicCacheableApiPath('/auth/login'), false);
  assert.equal(isPublicCacheableApiPath('/auth/me'), false);
  assert.equal(isPublicCacheableApiPath('/auth/set-new-password'), false);
  assert.equal(isPublicCacheableApiPath('/profile'), false);
  assert.equal(isPublicCacheableApiPath('/search-topic/topics'), false);
  assert.equal(isPublicCacheableApiPath('/contact-us'), false);
  assert.equal(isPublicCacheableApiPath('/search?q=cambodia'), false);
  assert.equal(isPublicCacheableApiPath('/recommendations/../profile'), false);
});
