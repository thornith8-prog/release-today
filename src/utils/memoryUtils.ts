import type { MemorySettings } from '../types/models';

export const DEFAULT_MEMORY_SETTINGS: MemorySettings = {
  memoryEnabled: true,
  personalizationStrength: 0.5,
  retainDays: 90,
  allowCrossSession: true,
  explicitInterests: [],
  blockedTopics: [],
};

export const RETENTION_PRESET_DAYS = [7, 30, 90, 180, 365] as const;
export const MAX_MEMORY_TAGS = 30;
export const MAX_MEMORY_TAG_LENGTH = 60;

export interface RankedMemoryEntry {
  label: string;
  weight: number;
  percent: number;
}

export function clampPersonalizationStrength(value: number): number {
  if (!Number.isFinite(value)) return DEFAULT_MEMORY_SETTINGS.personalizationStrength;
  const clamped = Math.min(1, Math.max(0, value));
  return Math.round(clamped * 100) / 100;
}

export function clampRetainDays(value: number): number {
  if (!Number.isFinite(value)) return DEFAULT_MEMORY_SETTINGS.retainDays;
  return Math.min(365, Math.max(1, Math.round(value)));
}

export function normalizeMemoryTag(raw: string): string {
  return raw.trim().replace(/\s+/g, ' ').slice(0, MAX_MEMORY_TAG_LENGTH);
}

export function addMemoryTag(
  list: string[],
  raw: string,
  maxItems: number = MAX_MEMORY_TAGS,
): { list: string[]; added: boolean; error?: 'empty' | 'duplicate' | 'limit' } {
  const cleaned = normalizeMemoryTag(raw);
  if (!cleaned) {
    return { list, added: false, error: 'empty' };
  }
  const lower = cleaned.toLowerCase();
  if (list.some((item) => item.toLowerCase() === lower)) {
    return { list, added: false, error: 'duplicate' };
  }
  if (list.length >= maxItems) {
    return { list, added: false, error: 'limit' };
  }
  return { list: [...list, cleaned], added: true };
}

export function removeMemoryTag(list: string[], target: string): string[] {
  const lower = target.toLowerCase();
  return list.filter((item) => item.toLowerCase() !== lower);
}

export function isMemorySettingsDirty(
  current: MemorySettings,
  initial: MemorySettings,
): boolean {
  if (current.memoryEnabled !== initial.memoryEnabled) return true;
  if (current.allowCrossSession !== initial.allowCrossSession) return true;
  if (
    clampPersonalizationStrength(current.personalizationStrength) !==
    clampPersonalizationStrength(initial.personalizationStrength)
  ) {
    return true;
  }
  if (clampRetainDays(current.retainDays) !== clampRetainDays(initial.retainDays)) {
    return true;
  }
  if (current.explicitInterests.length !== initial.explicitInterests.length) return true;
  if (current.blockedTopics.length !== initial.blockedTopics.length) return true;
  for (let i = 0; i < current.explicitInterests.length; i += 1) {
    if (current.explicitInterests[i] !== initial.explicitInterests[i]) return true;
  }
  for (let i = 0; i < current.blockedTopics.length; i += 1) {
    if (current.blockedTopics[i] !== initial.blockedTopics[i]) return true;
  }
  return false;
}

export function buildMemorySettingsRequest(settings: MemorySettings): {
  query: {
    memory_enabled: boolean;
    personalization_strength: number;
    retain_days: number;
    allow_cross_session: boolean;
  };
  body: {
    explicit_interests: string[];
    blocked_topics: string[];
  };
} {
  return {
    query: {
      memory_enabled: Boolean(settings.memoryEnabled),
      personalization_strength: clampPersonalizationStrength(settings.personalizationStrength),
      retain_days: clampRetainDays(settings.retainDays),
      allow_cross_session: Boolean(settings.allowCrossSession),
    },
    body: {
      explicit_interests: settings.explicitInterests
        .map(normalizeMemoryTag)
        .filter((s) => s.length > 0),
      blocked_topics: settings.blockedTopics
        .map(normalizeMemoryTag)
        .filter((s) => s.length > 0),
    },
  };
}

export function formatStrengthPercent(strength: number): string {
  const clamped = clampPersonalizationStrength(strength);
  return `${Math.round(clamped * 100)}%`;
}

export function toRankedMemoryWeights(
  weights: Record<string, number>,
  limit = 12,
): RankedMemoryEntry[] {
  const entries = Object.entries(weights)
    .filter(([label, value]) => label.trim().length > 0 && Number.isFinite(value) && value > 0)
    .map(([label, weight]) => ({ label: label.trim(), weight }))
    .sort((a, b) => b.weight - a.weight || a.label.localeCompare(b.label))
    .slice(0, limit);

  if (entries.length === 0) return [];
  const maxWeight = entries[0].weight;
  const denom = maxWeight > 1 ? maxWeight : 1;

  return entries.map((entry) => ({
    label: entry.label,
    weight: Math.round(entry.weight * 100) / 100,
    percent: Math.min(100, Math.max(4, Math.round((entry.weight / denom) * 100))),
  }));
}

export function formatWeightLabel(weight: number): string {
  if (!Number.isFinite(weight) || weight <= 0) return '0%';
  if (weight <= 1) {
    return `${Math.round(weight * 100)}%`;
  }
  return Number.isInteger(weight) ? String(weight) : weight.toFixed(1);
}
