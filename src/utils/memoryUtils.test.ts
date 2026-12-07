import test from 'node:test';
import assert from 'node:assert/strict';
import {
  parseMemoryProfile,
  parseMemorySettings,
  parseMemoryStats,
} from '../types/models';
import {
  addMemoryTag,
  buildMemorySettingsRequest,
  clampPersonalizationStrength,
  clampRetainDays,
  DEFAULT_MEMORY_SETTINGS,
  formatStrengthPercent,
  formatWeightLabel,
  isMemorySettingsDirty,
  removeMemoryTag,
  toRankedMemoryWeights,
} from './memoryUtils';

test('parseMemorySettings returns defaults when payload is empty', () => {
  const parsed = parseMemorySettings({});
  assert.deepEqual(parsed, {
    ...DEFAULT_MEMORY_SETTINGS,
    updatedAt: undefined,
  });
});

test('parseMemorySettings clamps out-of-range strength and retain_days and deduplicates tags', () => {
  const parsed = parseMemorySettings({
    code: 0,
    status: 'success',
    data: {
      memory_enabled: false,
      personalization_strength: 1.85,
      retain_days: 999,
      allow_cross_session: false,
      explicit_interests: ['  AI  ', 'ai', 'Cambodia Economy'],
      blocked_topics: ['Gossip', 'gossip', ''],
    },
  });

  assert.equal(parsed.memoryEnabled, false);
  assert.equal(parsed.personalizationStrength, 1);
  assert.equal(parsed.retainDays, 365);
  assert.equal(parsed.allowCrossSession, false);
  assert.deepEqual(parsed.explicitInterests, ['AI', 'Cambodia Economy']);
  assert.deepEqual(parsed.blockedTopics, ['Gossip']);
});

test('clampPersonalizationStrength and clampRetainDays enforce strict bounds', () => {
  assert.equal(clampPersonalizationStrength(-0.4), 0);
  assert.equal(clampPersonalizationStrength(0.666), 0.67);
  assert.equal(clampPersonalizationStrength(2), 1);
  assert.equal(clampPersonalizationStrength(Number.NaN), 0.5);

  assert.equal(clampRetainDays(0), 1);
  assert.equal(clampRetainDays(30.4), 30);
  assert.equal(clampRetainDays(500), 365);
  assert.equal(clampRetainDays(Number.NaN), 90);
});

test('addMemoryTag and removeMemoryTag prevent duplicates and enforce max count', () => {
  const first = addMemoryTag([], '  Climate   Tech ');
  assert.equal(first.added, true);
  assert.deepEqual(first.list, ['Climate Tech']);

  const dup = addMemoryTag(first.list, 'climate tech');
  assert.equal(dup.added, false);
  assert.equal(dup.error, 'duplicate');

  const empty = addMemoryTag(first.list, '   ');
  assert.equal(empty.added, false);
  assert.equal(empty.error, 'empty');

  const capped = addMemoryTag(['a', 'b'], 'c', 2);
  assert.equal(capped.added, false);
  assert.equal(capped.error, 'limit');

  assert.deepEqual(removeMemoryTag(['AI', 'Finance'], 'ai'), ['Finance']);
});

test('buildMemorySettingsRequest maps scalar prefs to query params and lists to JSON body', () => {
  const req = buildMemorySettingsRequest({
    memoryEnabled: true,
    personalizationStrength: 0.75,
    retainDays: 30,
    allowCrossSession: false,
    explicitInterests: ['  AI Policy  ', 'Khmer Culture'],
    blockedTopics: ['Celebrity'],
  });

  assert.deepEqual(req, {
    query: {
      memory_enabled: true,
      personalization_strength: 0.75,
      retain_days: 30,
      allow_cross_session: false,
    },
    body: {
      explicit_interests: ['AI Policy', 'Khmer Culture'],
      blocked_topics: ['Celebrity'],
    },
  });
});

test('isMemorySettingsDirty detects scalar and list changes accurately', () => {
  const base = { ...DEFAULT_MEMORY_SETTINGS };
  assert.equal(isMemorySettingsDirty(base, { ...base }), false);
  assert.equal(
    isMemorySettingsDirty({ ...base, retainDays: 30 }, base),
    true,
  );
  assert.equal(
    isMemorySettingsDirty({ ...base, blockedTopics: ['Sports'] }, base),
    true,
  );
});

test('parseMemoryProfile and toRankedMemoryWeights sort signals descending and compute percentages', () => {
  const profile = parseMemoryProfile({
    code: 0,
    status: 'success',
    data: {
      has_profile: true,
      interest_keywords: { cambodia: 0.45, ai: 0.92, startup: 0.68 },
      source_affinity: { 'Khmer Times': 0.84, 'Phnom Penh Post': 0.52 },
      category_weights: { technology: 0.9, business: 0.4 },
      time_preference: { morning: 0.7, evening: 0.3 },
      version: 4,
    },
  });

  assert.equal(profile.hasProfile, true);
  assert.equal(profile.version, 4);

  const ranked = toRankedMemoryWeights(profile.interestKeywords);
  assert.deepEqual(
    ranked.map((r) => r.label),
    ['ai', 'startup', 'cambodia'],
  );
  assert.equal(ranked[0].percent, 92);
  assert.equal(formatWeightLabel(0.92), '92%');
  assert.equal(formatWeightLabel(14), '14');
  assert.equal(formatStrengthPercent(0.75), '75%');
});

test('parseMemoryStats reads 30-day summary fields cleanly', () => {
  const stats = parseMemoryStats({
    code: 0,
    status: 'success',
    data: {
      clicks_last_30_days: 28,
      searches_last_30_days: 14,
      has_long_term_profile: true,
      learned_keywords_count: 19,
      profile_version: 3,
    },
  });

  assert.deepEqual(stats, {
    clicksLast30Days: 28,
    searchesLast30Days: 14,
    hasLongTermProfile: true,
    learnedKeywordsCount: 19,
    profileVersion: 3,
  });
});
