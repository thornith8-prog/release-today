import test from 'node:test';
import assert from 'node:assert/strict';
import type { ArticleData } from '../types/models';
import {
  estimateReadingMinutes,
  formatRelativeTime,
  getArticleStorageKey,
  isArticleInSavedList,
  MAX_READING_HISTORY,
  MAX_SAVED_ARTICLES,
  recordReadingHistoryEntry,
  removeReadingHistoryEntry,
  toggleSavedArticleEntry,
  type ReadingHistoryEntry,
  type SavedArticleEntry,
} from './readingUtils';

function makeArticle(overrides: Partial<ArticleData> = {}): ArticleData {
  return {
    imageUrl: '',
    ...overrides,
  };
}

test('getArticleStorageKey prioritizes id, then normalized url, then title|source', () => {
  assert.equal(
    getArticleStorageKey(makeArticle({ id: 42, url: 'https://a.com', title: 'T' })),
    'id:42',
  );
  assert.equal(
    getArticleStorageKey(makeArticle({ url: '  HTTPS://Example.com/Post  ', title: 'T' })),
    'url:https://example.com/post',
  );
  assert.equal(
    getArticleStorageKey(makeArticle({ title: 'Breaking News', source: 'Release Today' })),
    'meta:breaking news|release today',
  );
});

test('toggleSavedArticleEntry adds, removes, and enforces max saved limit', () => {
  const first = makeArticle({ id: 101, title: 'First story' });
  const added = toggleSavedArticleEntry([], first, 1000);
  assert.equal(added.saved, true);
  assert.equal(added.items.length, 1);
  assert.equal(isArticleInSavedList(added.items, first), true);

  const removed = toggleSavedArticleEntry(added.items, first, 2000);
  assert.equal(removed.saved, false);
  assert.equal(removed.items.length, 0);
  assert.equal(isArticleInSavedList(removed.items, first), false);

  let full: SavedArticleEntry[] = [];
  for (let i = 0; i < MAX_SAVED_ARTICLES + 5; i += 1) {
    full = toggleSavedArticleEntry(full, makeArticle({ id: i + 1, title: `Title ${i}` }), i).items;
  }
  assert.equal(full.length, MAX_SAVED_ARTICLES);
  assert.equal(full[0].article.id, MAX_SAVED_ARTICLES + 5);
});

test('recordReadingHistoryEntry deduplicates, prepends latest, removes, and enforces max limit', () => {
  const a1 = makeArticle({ id: 1, title: 'Story 1' });
  const a2 = makeArticle({ id: 2, title: 'Story 2' });
  let history: ReadingHistoryEntry[] = [];

  history = recordReadingHistoryEntry(history, a1, 1000);
  history = recordReadingHistoryEntry(history, a2, 2000);
  history = recordReadingHistoryEntry(history, a1, 3000);

  assert.equal(history.length, 2);
  assert.equal(history[0].article.id, 1);
  assert.equal(history[0].readAt, 3000);

  history = removeReadingHistoryEntry(history, a1);
  assert.equal(history.length, 1);
  assert.equal(history[0].article.id, 2);

  let capped: ReadingHistoryEntry[] = [];
  for (let i = 0; i < MAX_READING_HISTORY + 10; i += 1) {
    capped = recordReadingHistoryEntry(
      capped,
      makeArticle({ id: i + 1, title: `H ${i}` }),
      i,
    );
  }
  assert.equal(capped.length, MAX_READING_HISTORY);
  assert.equal(capped[0].article.id, MAX_READING_HISTORY + 10);
});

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

test('formatRelativeTime formats seconds, minutes, hours, days, and older dates in EN and KM', () => {
  const now = 1_750_000_000_000;
  assert.equal(formatRelativeTime(now - 20_000, 'en', now), 'Just now');
  assert.equal(formatRelativeTime(now - 20_000, 'km', now), 'ថ្មីៗនេះ');

  assert.equal(formatRelativeTime(now - 5 * 60_000, 'en', now), '5m ago');
  assert.equal(formatRelativeTime(now - 5 * 60_000, 'km', now), '5 នាទីមុន');

  assert.equal(formatRelativeTime(now - 3 * 3_600_000, 'en', now), '3h ago');
  assert.equal(formatRelativeTime(now - 3 * 3_600_000, 'km', now), '3 ម៉ោងមុន');

  assert.equal(formatRelativeTime(now - 4 * 86_400_000, 'en', now), '4d ago');
  assert.equal(formatRelativeTime(now - 4 * 86_400_000, 'km', now), '4 ថ្ងៃមុន');

  const older = Date.UTC(2025, 0, 15, 12, 0, 0);
  assert.match(formatRelativeTime(older, 'en', now), /^\d{2}\/Jan\/2025$/);
});
