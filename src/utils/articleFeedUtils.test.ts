import test from 'node:test';
import assert from 'node:assert/strict';
import {
  computeNextPageState,
  getArticleIdentity,
  mergeUniqueArticles,
} from './articleFeedUtils';
import { parseArticlesResponse } from '../types/models';

test('getArticleIdentity prefers numeric id and falls back to trimmed url', () => {
  assert.equal(
    getArticleIdentity({ id: 4767, url: 'https://example.com/1', imageUrl: '' }),
    'id:4767',
  );
  assert.equal(
    getArticleIdentity({ url: '  https://example.com/abc  ', imageUrl: '' }),
    'url:https://example.com/abc',
  );
  assert.equal(getArticleIdentity({ url: '   ', imageUrl: '' }), null);
});

test('mergeUniqueArticles deduplicates across pages while preserving order', () => {
  const page1 = [
    { id: 1, title: 'One', imageUrl: '' },
    { id: 2, title: 'Two', imageUrl: '' },
  ];
  const page2 = [
    { id: 2, title: 'Two Duplicate', imageUrl: '' },
    { id: 3, title: 'Three', imageUrl: '' },
    { id: 4, title: 'Four', imageUrl: '' },
  ];

  const { merged, addedCount } = mergeUniqueArticles(page1, page2);
  assert.equal(addedCount, 2);
  assert.deepEqual(
    merged.map((a) => a.id),
    [1, 2, 3, 4],
  );
});

test('parseArticlesResponse extracts pagination metadata from /recommendations/ envelope', () => {
  const parsed = parseArticlesResponse({
    code: 0,
    status: 'success',
    message: 'Recommendations retrieved successfully.',
    data: [{ id: 4767, title: 'Headline', image_url: '' }],
    pagination: {
      page: 1,
      limit: 10,
      total: 4668,
      total_pages: 467,
      has_next: true,
      has_prev: false,
    },
  });

  assert.equal(parsed.data.length, 1);
  assert.equal(parsed.data[0].id, 4767);
  assert.deepEqual(parsed.pagination, {
    page: 1,
    limit: 10,
    total: 4668,
    totalPages: 467,
    hasNext: true,
    hasPrev: false,
  });
});

test('computeNextPageState advances page 1 -> 2 -> 3 using pagination.hasNext', () => {
  const afterPage1 = computeNextPageState({
    requestedPage: 1,
    pageLimit: 10,
    incomingCount: 10,
    addedCount: 10,
    pagination: { page: 1, limit: 10, total: 4668, totalPages: 467, hasNext: true, hasPrev: false },
  });
  assert.deepEqual(afterPage1, { currentPage: 1, nextPage: 2, hasMore: true });

  const afterPage2WithOverlap = computeNextPageState({
    requestedPage: 2,
    pageLimit: 10,
    incomingCount: 10,
    addedCount: 0,
    pagination: { page: 2, limit: 10, total: 4668, totalPages: 467, hasNext: true, hasPrev: true },
  });
  // Even if a single page overlaps existing items, explicit hasNext=true still advances to page 3
  assert.deepEqual(afterPage2WithOverlap, { currentPage: 2, nextPage: 3, hasMore: true });

  const afterLastPage = computeNextPageState({
    requestedPage: 467,
    pageLimit: 10,
    incomingCount: 8,
    addedCount: 8,
    pagination: { page: 467, limit: 10, total: 4668, totalPages: 467, hasNext: false, hasPrev: true },
  });
  assert.deepEqual(afterLastPage, { currentPage: 467, nextPage: 468, hasMore: false });
});

test('computeNextPageState stops cleanly on empty page or fallback when pagination metadata is absent', () => {
  const emptyPage = computeNextPageState({
    requestedPage: 999,
    pageLimit: 10,
    incomingCount: 0,
    addedCount: 0,
    pagination: { page: 999, limit: 10, total: 4668, totalPages: 467, hasNext: false, hasPrev: true },
  });
  assert.deepEqual(emptyPage, { currentPage: 999, nextPage: 1000, hasMore: false });

  const fallbackPartial = computeNextPageState({
    requestedPage: 3,
    pageLimit: 10,
    incomingCount: 6,
    addedCount: 6,
  });
  assert.deepEqual(fallbackPartial, { currentPage: 3, nextPage: 4, hasMore: false });

  const fallbackFull = computeNextPageState({
    requestedPage: 3,
    pageLimit: 10,
    incomingCount: 10,
    addedCount: 10,
  });
  assert.deepEqual(fallbackFull, { currentPage: 3, nextPage: 4, hasMore: true });
});
