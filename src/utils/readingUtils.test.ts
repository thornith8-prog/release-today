import test from 'node:test';
import assert from 'node:assert/strict';
import type { ArticleData } from '../types/models';
import { estimateReadingMinutes } from './readingUtils';

function makeArticle(overrides: Partial<ArticleData> = {}): ArticleData {
  return {
    imageUrl: '',
    ...overrides,
  };
}

test('estimateReadingMinutes supports short, long English, and Khmer text', () => {
  assert.equal(estimateReadingMinutes(makeArticle({ title: 'Short' })), 1);

  const longEnglish = Array.from({ length: 620 }, () => 'word').join(' ');
  assert.equal(
    estimateReadingMinutes(makeArticle({ title: 'Long', bodyText: longEnglish })),
    3,
  );

  const khmerText = 'ព័ត៌មានកម្ពុជាប្រចាំថ្ងៃ'.repeat(120);
  assert.ok(
    estimateReadingMinutes(makeArticle({ title: 'ព័ត៌មាន', bodyText: khmerText })) >= 3,
  );
});
