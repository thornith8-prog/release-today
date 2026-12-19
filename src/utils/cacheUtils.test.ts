import test from 'node:test';
import assert from 'node:assert/strict';

function installMockLocalStorage() {
  const store = new Map<string, string>();
  const mockStorage = {
    getItem(key: string) {
      return store.has(key) ? store.get(key)! : null;
    },
    setItem(key: string, value: string) {
      store.set(key, String(value));
    },
    removeItem(key: string) {
      store.delete(key);
    },
    clear() {
      store.clear();
    },
  };
  Object.defineProperty(globalThis, 'window', {
    value: { localStorage: mockStorage },
    configurable: true,
  });
  return store;
}

test('FeedCacheStorage persists scoped home & more recommendations and seeds More from Home cache', async () => {
  const store = installMockLocalStorage();
  const { FeedCacheStorage } = await import('../core/storage');

  const homeItems = Array.from({ length: 12 }, (_, idx) => ({
    id: 1000 + idx,
    title: `Headline ${idx + 1}`,
    summary: `Summary ${idx + 1}`,
    source: 'Release Today',
    url: `https://example.com/a/${idx + 1}`,
    imageUrl: `https://cdn.example.com/a/${idx + 1}.jpg`,
  }));

  FeedCacheStorage.saveHomeArticles(homeItems, null);
  const anonHome = FeedCacheStorage.getHomeArticles(null);
  assert.ok(anonHome);
  assert.equal(anonHome.data.length, 12);
  assert.equal(anonHome.isFresh, true);

  // Before More has its own cache, getMoreArticles seeds immediately from Home cache (first 10 items)
  const seededMore = FeedCacheStorage.getMoreArticles(null);
  assert.ok(seededMore);
  assert.equal(seededMore.data.articles.length, 10);
  assert.equal(seededMore.data.articles[0].id, 1000);
  assert.equal(seededMore.isFresh, false);

  // Saving user-scoped recommendations isolates them from anonymous scope
  const userItems = [
    {
      id: 9001,
      title: 'Personalized Story',
      summary: 'Tailored summary',
      source: 'Tech Source',
      url: 'https://example.com/p/9001',
      imageUrl: 'https://cdn.example.com/p/9001.jpg',
    },
  ];
  FeedCacheStorage.saveMoreArticles(
    {
      articles: userItems,
      pagination: { page: 1, limit: 10, total: 50, totalPages: 5, hasNext: true, hasPrev: false },
    },
    'user-42',
  );

  const userMore = FeedCacheStorage.getMoreArticles('user-42');
  assert.ok(userMore);
  assert.equal(userMore.data.articles.length, 1);
  assert.equal(userMore.data.articles[0].id, 9001);
  assert.equal(userMore.data.pagination?.totalPages, 5);

  // Anonymous scope remains untouched
  const stillAnonMore = FeedCacheStorage.getMoreArticles(null);
  assert.equal(stillAnonMore?.data.articles[0].id, 1000);

  // Verify 6-day-old cache stays usable (instant render) while >7-day cache expires
  const raw = store.get('feed.home_articles.v1.anon');
  assert.ok(raw);
  const parsed = JSON.parse(raw) as { v: number; updatedAt: number; data: unknown[] };
  parsed.updatedAt = Date.now() - 6 * 24 * 60 * 60_000;
  store.set('feed.home_articles.v1.anon', JSON.stringify(parsed));

  const sixDayOld = FeedCacheStorage.getHomeArticles(null);
  assert.ok(sixDayOld);
  assert.equal(sixDayOld.data.length, 12);
  assert.equal(sixDayOld.isFresh, false);

  parsed.updatedAt = Date.now() - 8 * 24 * 60 * 60_000;
  store.set('feed.home_articles.v1.anon', JSON.stringify(parsed));
  assert.equal(FeedCacheStorage.getHomeArticles(null), null);
});

test('FeedCacheStorage isolates en and km recommendations caches', async () => {
  installMockLocalStorage();
  const { FeedCacheStorage } = await import('../core/storage');

  const enItems = [
    {
      id: 1,
      title: 'English Tech Update',
      summary: 'Summary in English',
      source: 'Global News',
      url: 'https://example.com/en/1',
      imageUrl: 'https://cdn.example.com/en/1.jpg',
    },
  ];
  const kmItems = [
    {
      id: 2,
      title: 'ព័ត៌មានបច្ចេកវិទ្យា',
      summary: 'សេចក្តីសង្ខេបជាភាសាខ្មែរ',
      source: 'Khmer News',
      url: 'https://example.com/km/2',
      imageUrl: 'https://cdn.example.com/km/2.jpg',
    },
  ];

  FeedCacheStorage.saveHomeArticles(enItems, null, 'en');
  FeedCacheStorage.saveHomeArticles(kmItems, null, 'km');

  const cachedEn = FeedCacheStorage.getHomeArticles(null, 'en');
  const cachedKm = FeedCacheStorage.getHomeArticles(null, 'km');
  assert.equal(cachedEn?.data[0]?.id, 1);
  assert.equal(cachedKm?.data[0]?.id, 2);

  const seededMoreEn = FeedCacheStorage.getMoreArticles(null, 'en');
  const seededMoreKm = FeedCacheStorage.getMoreArticles(null, 'km');
  assert.equal(seededMoreEn?.data.articles[0]?.id, 1);
  assert.equal(seededMoreKm?.data.articles[0]?.id, 2);
});

