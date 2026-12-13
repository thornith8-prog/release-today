import test from 'node:test';
import assert from 'node:assert/strict';
import {
  canServeAdsOnScreen,
  filterEnglishArticles,
  isAdEligibleRoute,
  isArticlePrincipallyEnglish,
  isContentPrincipallyEnglish,
  isRichEnglishArticleForAds,
  isSupportedAdSenseLanguage,
} from './adPolicyUtils';

test('isSupportedAdSenseLanguage allows only English and blocks Khmer', () => {
  assert.equal(isSupportedAdSenseLanguage('en'), true);
  assert.equal(isSupportedAdSenseLanguage('km'), false);
});

test('isAdEligibleRoute allows only editorial publisher routes and rejects tools/settings/search/404', () => {
  assert.equal(isAdEligibleRoute('/'), true);
  assert.equal(isAdEligibleRoute('/more'), true);
  assert.equal(isAdEligibleRoute('/article/5674'), true);

  assert.equal(isAdEligibleRoute('/settings'), false);
  assert.equal(isAdEligibleRoute('/memory'), false);
  assert.equal(isAdEligibleRoute('/meeting'), false);
  assert.equal(isAdEligibleRoute('/for-fun'), false);
  assert.equal(isAdEligibleRoute('/agent'), false);
  assert.equal(isAdEligibleRoute('/search'), false);
  assert.equal(isAdEligibleRoute('/topics/12/entries'), false);
  assert.equal(isAdEligibleRoute('/telegram-support'), false);
  assert.equal(isAdEligibleRoute('/about'), false);
  assert.equal(isAdEligibleRoute('/what-we-do'), false);
  assert.equal(isAdEligibleRoute('/terms'), false);
  assert.equal(isAdEligibleRoute('/privacy'), false);
  assert.equal(isAdEligibleRoute('/does-not-exist'), false);
});

test('isContentPrincipallyEnglish rejects Khmer-dominated feeds and thin text', () => {
  assert.equal(
    isContentPrincipallyEnglish([
      'PM Grants Minebea Exclusive 10-Year Ball Bearing Rights in Cambodia',
      'Cambodia has agreed to grant Japanese company Minebea exclusive production rights to expand investment.',
    ]),
    true,
  );

  assert.equal(
    isContentPrincipallyEnglish([
      'ផ្ទុះរោងចក្រផលិតអាវុធនៅស៊ែរប៊ី ស្លាប់ និងរបួសមនុស្សយ៉ាងតិច ៧០០នាក់',
      'អាជ្ញាធរបានប្រកាសដាក់ក្រុងក្នុងស្ថានភាពអាសន្ន និងបានជម្លៀសប្រជាជនជាច្រើននាក់។',
    ]),
    false,
  );

  assert.equal(isContentPrincipallyEnglish(['Too short']), false);
});

test('filterEnglishArticles retains English stories and excludes Khmer-only stories', () => {
  const mixed = [
    {
      id: 1,
      title: 'Cambodia Rolls Out $1.2B Multi-Crisis Package as Economic Growth Slows',
      summary: 'New policy support targets tourism, manufacturing, and export logistics.',
      imageUrl: '',
    },
    {
      id: 2,
      title: 'អាជ្ញាធរអ៊ីរ៉ង់ ប្រកាសហាមនាវា',
      summary: 'សេចក្តីប្រកាសព័ត៌មានអន្តរជាតិ',
      imageUrl: '',
    },
  ];
  const filtered = filterEnglishArticles(mixed);
  assert.equal(filtered.length, 1);
  assert.equal(filtered[0].id, 1);
  assert.equal(isArticlePrincipallyEnglish(mixed[0]), true);
  assert.equal(isArticlePrincipallyEnglish(mixed[1]), false);
});

test('isRichEnglishArticleForAds requires substantial English article body or summary', () => {
  assert.equal(
    isRichEnglishArticleForAds({
      id: 5674,
      title: 'PM Grants Minebea Exclusive 10-Year Ball Bearing Rights in Cambodia',
      summary:
        'Prime Minister Hun Manet said on Tuesday that Cambodia has agreed to grant Japanese company Minebea 10-year exclusive right to produce ball bearings as an incentive to expand investment.',
      imageUrl: '',
    }),
    true,
  );

  assert.equal(
    isRichEnglishArticleForAds({
      id: 5675,
      title: 'Short Stub',
      summary: 'Too brief.',
      imageUrl: '',
    }),
    false,
  );
});

test('canServeAdsOnScreen blocks ads on offline, unsupported language, non-publisher routes, and loading/empty screens', () => {
  const base = {
    pathname: '/more',
    language: 'en' as const,
    isOnline: true,
    adsEnabled: true,
    hasPublisherContent: true,
    contentTexts: [
      'Cambodia and China Deepen Investment Cooperation Across Digital Logistics and Manufacturing Sectors',
    ],
  };

  assert.equal(canServeAdsOnScreen(base), true);
  assert.equal(canServeAdsOnScreen({ ...base, language: 'km' }), false);
  assert.equal(canServeAdsOnScreen({ ...base, isOnline: false }), false);
  assert.equal(canServeAdsOnScreen({ ...base, adsEnabled: false }), false);
  assert.equal(canServeAdsOnScreen({ ...base, hasPublisherContent: false }), false);
  assert.equal(canServeAdsOnScreen({ ...base, pathname: '/settings' }), false);
  assert.equal(canServeAdsOnScreen({ ...base, pathname: '/for-fun' }), false);
  assert.equal(canServeAdsOnScreen({ ...base, pathname: '/search' }), false);
  assert.equal(
    canServeAdsOnScreen({
      ...base,
      contentTexts: ['ព័ត៌មានថ្មីៗនៅកម្ពុជា និងតំបន់អាស៊ានប្រចាំថ្ងៃ'],
    }),
    false,
  );
});
