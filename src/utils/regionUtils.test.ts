import assert from 'node:assert/strict';
import test from 'node:test';
import {
  detectBrowserRegionLanguage,
  isCambodiaCountry,
  languageForCountry,
  normalizeCountryCode,
  parseRegionResponse,
  resolveRegionFromHeaders,
} from './regionUtils.ts';

test('normalizeCountryCode validates 2-letter ISO codes and rejects placeholders', () => {
  assert.equal(normalizeCountryCode('kh'), 'KH');
  assert.equal(normalizeCountryCode(' US '), 'US');
  assert.equal(normalizeCountryCode('XX'), null);
  assert.equal(normalizeCountryCode('T1'), null);
  assert.equal(normalizeCountryCode('KHM'), null);
  assert.equal(normalizeCountryCode(''), null);
});

test('isCambodiaCountry and languageForCountry map KH -> km and others -> en', () => {
  assert.equal(isCambodiaCountry('KH'), true);
  assert.equal(isCambodiaCountry('kh'), true);
  assert.equal(isCambodiaCountry('US'), false);
  assert.equal(languageForCountry('KH'), 'km');
  assert.equal(languageForCountry('SG'), 'en');
  assert.equal(languageForCountry(null), 'en');
});

test('resolveRegionFromHeaders prioritizes CDN country headers and supports query override', () => {
  const kh = resolveRegionFromHeaders({ 'x-vercel-ip-country': 'KH' });
  assert.deepEqual(kh, {
    countryCode: 'KH',
    isCambodia: true,
    defaultLanguage: 'km',
    source: 'header',
  });

  const us = resolveRegionFromHeaders({ 'cf-ipcountry': 'US' });
  assert.deepEqual(us, {
    countryCode: 'US',
    isCambodia: false,
    defaultLanguage: 'en',
    source: 'header',
  });

  const override = resolveRegionFromHeaders({ 'x-vercel-ip-country': 'US' }, 'KH');
  assert.deepEqual(override, {
    countryCode: 'KH',
    isCambodia: true,
    defaultLanguage: 'km',
    source: 'query',
  });

  const fallback = resolveRegionFromHeaders({});
  assert.deepEqual(fallback, {
    countryCode: null,
    isCambodia: false,
    defaultLanguage: 'en',
    source: 'fallback',
  });
});

test('detectBrowserRegionLanguage returns km for Asia/Phnom_Penh or km-KH and en otherwise', () => {
  assert.equal(
    detectBrowserRegionLanguage({ timeZone: 'Asia/Phnom_Penh', locales: ['en-US'] }),
    'km',
  );
  assert.equal(
    detectBrowserRegionLanguage({ timeZone: 'UTC', locales: ['km-KH', 'en-US'] }),
    'km',
  );
  assert.equal(
    detectBrowserRegionLanguage({ timeZone: 'America/Los_Angeles', locales: ['en-US'] }),
    'en',
  );
  assert.equal(
    detectBrowserRegionLanguage({ timeZone: 'Asia/Singapore', locales: ['en-SG'] }),
    'en',
  );
});

test('parseRegionResponse decodes server payload cleanly', () => {
  assert.deepEqual(
    parseRegionResponse({
      countryCode: 'KH',
      isCambodia: true,
      defaultLanguage: 'km',
      source: 'header',
    }),
    {
      countryCode: 'KH',
      isCambodia: true,
      defaultLanguage: 'km',
      source: 'header',
    },
  );
  assert.equal(parseRegionResponse(null), null);
});
