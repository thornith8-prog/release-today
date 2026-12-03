import test from 'node:test';
import assert from 'node:assert/strict';
import {
  buildImageProxyUrl,
  clearFailedImages,
  hasFailedImage,
  hasLoadedImage,
  markImageFailed,
  markImageLoaded,
  resolveFallbackImageSrc,
  resolveInitialImageSrc,
  shouldPreferImageProxy,
} from './imageUtils';

test('shouldPreferImageProxy detects known CORP-blocked Cambodian news hosts', () => {
  assert.equal(shouldPreferImageProxy('https://postkhmer.com/wp-content/uploads/2026/a.jpg'), true);
  assert.equal(shouldPreferImageProxy('https://image.thmeythmey.com/pictures/a.jpg'), true);
  assert.equal(shouldPreferImageProxy('https://image.freshnewsasia.com/a.jpg'), false);
});

test('resolveInitialImageSrc optimizes RFI width and proxies CORP-blocked hosts', () => {
  assert.equal(
    resolveInitialImageSrc('https://s.rfi.fr/media/display/abc/w:1280/p:16x9/photo.jpg'),
    'https://s.rfi.fr/media/display/abc/w:480/p:16x9/photo.jpg',
  );
  assert.equal(
    resolveInitialImageSrc('https://postkhmer.com/img.jpg'),
    buildImageProxyUrl('https://postkhmer.com/img.jpg'),
  );
  assert.equal(resolveInitialImageSrc('javascript:alert(1)'), '');
});

test('resolveFallbackImageSrc falls back once to /api/image and stops after proxy attempt', () => {
  const raw = 'https://example.com/photo.jpg';
  const fallback = resolveFallbackImageSrc(raw, raw);
  assert.equal(fallback, buildImageProxyUrl(raw));
  assert.equal(resolveFallbackImageSrc(raw, fallback!), null);
});

test('loaded and failed image caches track status and clear on network recovery', () => {
  const url = 'https://example.com/cached-thumb.jpg';
  assert.equal(hasLoadedImage(url), false);
  markImageLoaded(url);
  assert.equal(hasLoadedImage(url), true);

  const deadUrl = 'https://example.com/dead-logo.png';
  assert.equal(hasFailedImage(deadUrl), false);
  markImageFailed(deadUrl);
  assert.equal(hasFailedImage(deadUrl), true);
  clearFailedImages();
  assert.equal(hasFailedImage(deadUrl), false);
});
