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

test('parseArticlesResponse unwraps nested article objects from /recommendations/?explain=true', () => {
  const parsed = parseArticlesResponse({
    code: 0,
    status: 'success',
    message: 'Recommendations retrieved successfully with explanations.',
    data: [
      {
        article: {
          id: 9102,
          source: 'TechCrunch',
          url: 'https://techcrunch.com/example',
          title: 'Explained Recommendation',
          summary: 'Summary text',
          image_url: 'https://techcrunch.com/image.jpg',
          published_at: '2026-12-11T10:00:00Z',
        },
        explanation: {
          reason: 'Matches your interest in AI infrastructure',
          score: 0.92,
        },
      },
    ],
    pagination: {
      page: 1,
      limit: 12,
      total: 100,
      total_pages: 9,
      has_next: true,
      has_prev: false,
    },
  });

  assert.equal(parsed.data.length, 1);
  assert.equal(parsed.data[0].id, 9102);
  assert.equal(parsed.data[0].title, 'Explained Recommendation');
  assert.equal(parsed.data[0].source, 'TechCrunch');
  assert.equal(parsed.data[0].url, 'https://techcrunch.com/example');
  assert.equal(parsed.data[0].imageUrl, 'https://techcrunch.com/image.jpg');
  assert.equal(parsed.pagination?.totalPages, 9);
  assert.equal(parsed.pagination?.hasNext, true);
});

test('parseArticlesResponse supports items arrays and top-level pagination from /recommendations/?explain=false', () => {
  const parsed = parseArticlesResponse({
    total: 7743,
    page: 1,
    limit: 2,
    total_pages: 3872,
    has_next: true,
    has_prev: false,
    items: [
      {
        id: 551,
        source: 'Reuters',
        url: 'https://reuters.com/example',
        title: 'Items Array Headline',
        image_url: 'https://reuters.com/cover.png',
      },
    ],
  });

  assert.equal(parsed.data.length, 1);
  assert.equal(parsed.data[0].id, 551);
  assert.equal(parsed.data[0].title, 'Items Array Headline');
  assert.equal(parsed.data[0].imageUrl, 'https://reuters.com/cover.png');
  assert.deepEqual(parsed.pagination, {
    page: 1,
    limit: 2,
    total: 7743,
    totalPages: 3872,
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

test('haveArticlesChanged detects identical lists vs content or order changes', async () => {
  const { haveArticlesChanged } = await import('./articleFeedUtils');
  const base = [
    {
      id: 101,
      title: 'Breaking Story',
      summary: 'Summary A',
      source: 'Fresh News',
      imageUrl: 'https://cdn.example.com/a.jpg',
      publishedAt: '2026-12-12T10:00:00Z',
      significanceScore: 80,
    },
    {
      id: 102,
      title: 'Second Story',
      summary: 'Summary B',
      source: 'Reuters',
      imageUrl: 'https://cdn.example.com/b.jpg',
      publishedAt: '2026-12-12T09:00:00Z',
    },
  ];
  const cloned = base.map((item) => ({ ...item }));
  assert.equal(haveArticlesChanged(base, cloned), false);

  const reordered = [cloned[1], cloned[0]];
  assert.equal(haveArticlesChanged(base, reordered), true);

  const updatedSummary = [{ ...cloned[0], summary: 'Updated summary' }, cloned[1]];
  assert.equal(haveArticlesChanged(base, updatedSummary), true);

  const extra = [...cloned, { id: 103, title: 'Third', imageUrl: '' }];
  assert.equal(haveArticlesChanged(base, extra), true);
});

test('createArticleKeyFactory emits stable unique keys across duplicated or shifted items', async () => {
  const { createArticleKeyFactory } = await import('./articleFeedUtils');
  const nextKey = createArticleKeyFactory('home');
  assert.equal(nextKey({ id: 55, title: 'A', imageUrl: '' }, 0), 'home:id:55');
  assert.equal(nextKey({ id: 55, title: 'A dup', imageUrl: '' }, 1), 'home:id:55#2');
  assert.equal(
    nextKey({ url: 'https://example.com/x', title: 'B', imageUrl: '' }, 2),
    'home:url:https://example.com/x',
  );
  assert.equal(nextKey({ title: 'No identity', imageUrl: '' }, 3), 'home:idx:3');
});

test('havePartnersChanged detects identical partner lists vs changes', async () => {
  const { havePartnersChanged } = await import('./articleFeedUtils');
  const base = [
    { id: 1, name: 'Partner A', url: 'https://a.example.com', logoUrl: 'https://a.example.com/logo.png', displayOrder: 1 },
    { id: 2, name: 'Partner B', url: 'https://b.example.com', logoUrl: 'https://b.example.com/logo.png', displayOrder: 2 },
  ];
  assert.equal(havePartnersChanged(base, base.map((p) => ({ ...p }))), false);
  assert.equal(
    havePartnersChanged(base, [{ ...base[0], name: 'Partner A Updated' }, base[1]]),
    true,
  );
  assert.equal(havePartnersChanged(base, [base[1], base[0]]), true);
});


