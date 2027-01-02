export interface ArticleData {
  id?: number;
  source?: string;
  url?: string;
  title?: string;
  summary?: string;
  bodyText?: string;
  author?: string;
  category?: string;
  imageUrl: string;
  logoUrl?: string;
  clicks?: number;
  significanceScore?: number;
  publishedAt?: string;
  status?: boolean;
}

export interface ArticlesPagination {
  page?: number;
  limit?: number;
  total?: number;
  totalPages?: number;
  hasNext?: boolean;
  hasPrev?: boolean;
}

export interface ArticlesResponse {
  code?: number;
  status?: string;
  message?: string;
  data: ArticleData[];
  topicId?: number;
  pagination?: ArticlesPagination;
}

export interface PartnerItem {
  id?: number;
  name?: string;
  url?: string;
  logoUrl?: string;
  description?: string;
  isActive?: boolean;
  displayOrder?: number;
  createdAt?: string;
  updatedAt?: string;
}

export interface PartnerResponse {
  code?: number;
  status?: string;
  message?: string;
  data?: {
    total?: number;
    page?: number;
    limit?: number;
    totalPages?: number;
    items: PartnerItem[];
  };
}

export interface TopicItem {
  id?: number;
  name?: string;
  userId?: string;
  description?: string;
  entryCount?: number;
  createdAt?: string;
  updatedAt?: string;
}

export interface TopicsResponse {
  code?: number;
  status?: string;
  message?: string;
  data?: {
    total?: number;
    items: TopicItem[];
  };
}

export interface TopicEntryItem {
  id?: number;
  topicId?: number;
  userId?: string;
  prompt?: string;
  results?: ArticleData[];
  resultCount?: number;
  createdAt?: string;
}

export interface TopicEntriesResponse {
  code?: number;
  status?: string;
  message?: string;
  data?: {
    topicId?: number;
    topicName?: string;
    limit?: number;
    offset?: number;
    total?: number;
    items: TopicEntryItem[];
    entries: ArticleData[];
  };
}

export interface ChatTurn {
  id: string;
  prompt: string;
  timestamp: string;
  articles: ArticleData[];
  isLoading: boolean;
  error: string | null;
}

export interface SettingItem {
  id?: number;
  slug: string;
  title: string;
  contentHtml: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface AuthUserSummary {
  userId: string;
  username: string;
  email?: string;
  role: string;
  isActive: boolean;
  isVerified: boolean;
  mustChangePassword?: boolean;
  firstName?: string;
  lastName?: string;
  avatarUrl?: string;
}

export interface AppUser {
  name: string;
  provider: string;
  userId?: string;
  email?: string;
  isVerified: boolean;
  mustChangePassword?: boolean;
  avatarUrl?: string;
}

export interface UserProfile {
  id?: number;
  userId: string;
  username: string;
  email: string;
  role: string;
  roles: string[];
  permissions: string[];
  canAccessAdminPortal: boolean;
  isActive: boolean;
  isVerified: boolean;
  firstName: string | null;
  lastName: string | null;
  phoneNumber: string | null;
  bio: string | null;
  avatarUrl: string | null;
  preferences: Record<string, unknown> | null;
  createdAt?: string;
  updatedAt?: string;
}

export interface UserProfileUpdatePayload {
  first_name?: string | null;
  last_name?: string | null;
  phone_number?: string | null;
  bio?: string | null;
  avatar_url?: string | null;
  preferences?: Record<string, unknown> | null;
}

export interface AuthTokenResult {
  accessToken: string;
  refreshToken?: string;
  tokenType: string;
  expiresIn: number;
  mustChangePassword: boolean;
  user: AuthUserSummary;
  message: string;
}

export interface AuthMeResult {
  mustChangePassword: boolean;
  user: AuthUserSummary;
}

export interface SetNewPasswordPayload {
  current_password: string;
  new_password: string;
  confirm_password: string;
}

export interface AuthActionResult {
  message: string;
  user?: AuthUserSummary;
}

export interface ContactMessageCreatePayload {
  username: string;
  email: string;
  title: string;
  message: string;
}

export interface ContactMessageResult {
  id?: number;
  username: string;
  email: string;
  title: string;
  message: string;
  status: string;
  emailSent: boolean;
  recipientEmail?: string;
  createdAt?: string;
  serverMessage?: string;
}

export interface PublicAdSlot {
  id: number;
  slotKey: string;
  name: string;
  placement: string;
  adUnitId: string | null;
  adFormat: string;
  adCode: string;
  displayOrder: number;
}

export interface PublicAdsConfig {
  adsEnabled: boolean;
  globalAdsEnabled: boolean;
  userAdsEnabled: boolean;
  adminAdsDisabled: boolean;
  publisherId: string | null;
  autoAdsEnabled: boolean;
  headScriptCode: string;
  slots: PublicAdSlot[];
}

export interface UserAdPreference {
  userId: string;
  userAdsEnabled: boolean;
  adminAdsDisabled: boolean;
  globalAdsEnabled: boolean;
  effectiveAdsEnabled: boolean;
  note: string | null;
  updatedAt?: string;
}

export interface MemorySettings {
  memoryEnabled: boolean;
  personalizationStrength: number;
  retainDays: number;
  allowCrossSession: boolean;
  explicitInterests: string[];
  blockedTopics: string[];
  updatedAt?: string;
}

export interface MemoryProfile {
  hasProfile: boolean;
  interestKeywords: Record<string, number>;
  sourceAffinity: Record<string, number>;
  categoryWeights: Record<string, number>;
  timePreference: Record<string, number>;
  version: number;
  updatedAt?: string;
}

export interface MemoryStats {
  clicksLast30Days: number;
  searchesLast30Days: number;
  hasLongTermProfile: boolean;
  learnedKeywordsCount: number;
  profileVersion: number;
}

function asRecord(val: unknown): Record<string, unknown> | null {
  return val !== null && typeof val === 'object' && !Array.isArray(val)
    ? (val as Record<string, unknown>)
    : null;
}

function toInt(val: unknown): number | undefined {
  if (typeof val === 'number' && Number.isFinite(val)) return Math.trunc(val);
  if (typeof val === 'string') {
    const parsed = parseInt(val, 10);
    return Number.isNaN(parsed) ? undefined : parsed;
  }
  return undefined;
}

function toStr(val: unknown): string | undefined {
  return val === null || val === undefined ? undefined : String(val);
}

export function getTopicLabel(topic: TopicItem): string {
  const trimmed = topic.name?.trim();
  return trimmed && trimmed.length > 0 ? trimmed : 'Topic';
}

export function getAuthDisplayName(summary: AuthUserSummary): string {
  const fullName = [summary.firstName, summary.lastName]
    .filter((s): s is string => typeof s === 'string' && s.trim().length > 0)
    .map((s) => s.trim())
    .join(' ');
  if (fullName.length > 0) return fullName;
  if (summary.username.trim().length > 0) return summary.username.trim();
  if (summary.email && summary.email.trim().length > 0) {
    return summary.email.split('@')[0];
  }
  return 'User';
}

function parseArticle(raw: unknown): ArticleData {
  const rawMap = asRecord(raw) ?? {};
  const json = asRecord(rawMap.article) ?? rawMap;
  return {
    id: toInt(json.id ?? json.article_id ?? json.articleId),
    source: toStr(json.source),
    url: toStr(json.url),
    title: toStr(json.title),
    summary: toStr(json.summary),
    bodyText: toStr(json.body_text ?? json.bodyText),
    author: toStr(json.author),
    category: toStr(json.category),
    imageUrl: toStr(json.image_url ?? json.imageUrl) ?? '',
    logoUrl: toStr(json.logo_url ?? json.logoUrl),
    clicks: toInt(json.clicks),
    significanceScore: toInt(json.significance_score ?? json.significanceScore),
    publishedAt: toStr(json.published_at ?? json.publishedAt),
    status: typeof json.status === 'boolean' ? json.status : undefined,
  };
}

export function parseSingleArticleResponse(raw: unknown): ArticleData | null {
  const json = asRecord(raw);
  if (!json) return null;
  const candidate = asRecord(json.data) ?? json;
  if (!candidate.id && !candidate.title && !candidate.url) return null;
  return parseArticle(candidate);
}

export function parseArticlesResponse(raw: unknown): ArticlesResponse {
  const json = asRecord(raw) ?? {};
  const nestedData = asRecord(json.data);
  const rawList = Array.isArray(json.data)
    ? json.data
    : Array.isArray(json.items)
      ? json.items
      : nestedData && Array.isArray(nestedData.items)
        ? nestedData.items
        : Array.isArray(raw)
          ? raw
          : [];
  const list = rawList.filter((item) => asRecord(item) !== null);

  const rawPagination = asRecord(json.pagination);
  const paginationSource =
    rawPagination ??
    (json.page !== undefined ||
    json.total !== undefined ||
    json.total_pages !== undefined ||
    json.totalPages !== undefined ||
    json.has_next !== undefined ||
    json.hasNext !== undefined
      ? json
      : null);

  const pagination: ArticlesPagination | undefined = paginationSource
    ? {
        page: toInt(paginationSource.page),
        limit: toInt(paginationSource.limit),
        total: toInt(paginationSource.total),
        totalPages: toInt(paginationSource.total_pages ?? paginationSource.totalPages),
        hasNext:
          typeof (paginationSource.has_next ?? paginationSource.hasNext) === 'boolean'
            ? Boolean(paginationSource.has_next ?? paginationSource.hasNext)
            : undefined,
        hasPrev:
          typeof (paginationSource.has_prev ?? paginationSource.hasPrev) === 'boolean'
            ? Boolean(paginationSource.has_prev ?? paginationSource.hasPrev)
            : undefined,
      }
    : undefined;

  return {
    code: toInt(json.code),
    status: toStr(json.status),
    message: toStr(json.message),
    topicId: toInt(json.topicId ?? json.topic_id),
    data: list.map(parseArticle),
    pagination,
  };
}

export function parsePartnerResponse(raw: unknown): PartnerResponse {
  const json = asRecord(raw) ?? {};
  const rawData = asRecord(json.data);
  const rawItems = rawData && Array.isArray(rawData.items) ? rawData.items : [];
  return {
    code: toInt(json.code),
    status: toStr(json.status),
    message: toStr(json.message),
    data: rawData
      ? {
          total: toInt(rawData.total),
          page: toInt(rawData.page),
          limit: toInt(rawData.limit),
          totalPages: toInt(rawData.total_pages ?? rawData.totalPages),
          items: rawItems.map((item) => {
            const m = asRecord(item) ?? {};
            return {
              id: toInt(m.id),
              name: toStr(m.name),
              url: toStr(m.url),
              logoUrl: toStr(m.logo_url ?? m.logoUrl),
              description: toStr(m.description),
              isActive: typeof m.is_active === 'boolean' ? m.is_active : undefined,
              displayOrder: toInt(m.display_order ?? m.displayOrder),
              createdAt: toStr(m.created_at ?? m.createdAt),
              updatedAt: toStr(m.updated_at ?? m.updatedAt),
            };
          }),
        }
      : undefined,
  };
}

export function parseTopicsResponse(raw: unknown): TopicsResponse {
  const json = asRecord(raw) ?? {};
  const rawData = asRecord(json.data);
  const rawItems = rawData && Array.isArray(rawData.items) ? rawData.items : [];
  return {
    code: toInt(json.code),
    status: toStr(json.status),
    message: toStr(json.message),
    data: rawData
      ? {
          total: toInt(rawData.total),
          items: rawItems.map((item) => {
            const m = asRecord(item) ?? {};
            return {
              id: toInt(m.id),
              name: toStr(m.name),
              userId: toStr(m.user_id ?? m.userId),
              description: toStr(m.description),
              entryCount: toInt(m.entry_count ?? m.entryCount),
              createdAt: toStr(m.created_at ?? m.createdAt),
              updatedAt: toStr(m.updated_at ?? m.updatedAt),
            };
          }),
        }
      : undefined,
  };
}

export function parseTopicEntriesResponse(raw: unknown): TopicEntriesResponse {
  const json = asRecord(raw) ?? {};
  const rawData = asRecord(json.data);
  if (!rawData) {
    return {
      code: toInt(json.code),
      status: toStr(json.status),
      message: toStr(json.message),
    };
  }

  let topicId = toInt(rawData.topic_id ?? rawData.topicId);
  let topicName = toStr(rawData.topic_name ?? rawData.topicName);
  const items: TopicEntryItem[] = [];
  const entries: ArticleData[] = [];
  const seenKeys = new Set<string>();

  const addUniqueEntry = (article: ArticleData) => {
    const key =
      article.id !== undefined
        ? `id:${article.id}`
        : article.url && article.url.length > 0
          ? `url:${article.url}`
          : null;
    if (key && seenKeys.has(key)) return;
    if (key) seenKeys.add(key);
    entries.push(article);
  };

  if (Array.isArray(rawData.entries)) {
    for (const v of rawData.entries) {
      if (asRecord(v)) addUniqueEntry(parseArticle(v));
    }
  }

  if (Array.isArray(rawData.items)) {
    for (const v of rawData.items) {
      const m = asRecord(v);
      if (!m) continue;
      let decodedResults: unknown[] = [];
      if (Array.isArray(m.results)) {
        decodedResults = m.results;
      } else if (typeof m.results === 'string' && m.results.trim().length > 0) {
        try {
          const parsed = JSON.parse(m.results);
          if (Array.isArray(parsed)) decodedResults = parsed;
        } catch {
          decodedResults = [];
        }
      }

      const results = decodedResults
        .filter((r) => asRecord(r) !== null)
        .map((r) => parseArticle(r));

      const item: TopicEntryItem = {
        id: toInt(m.id),
        topicId: toInt(m.topic_id ?? m.topicId),
        userId: toStr(m.user_id ?? m.userId),
        prompt: toStr(m.prompt),
        results,
        resultCount: toInt(m.result_count ?? m.resultCount),
        createdAt: toStr(m.created_at ?? m.createdAt),
      };
      items.push(item);

      if (results.length > 0) {
        for (const article of results) addUniqueEntry(article);
      } else if (m.title !== undefined || m.url !== undefined) {
        addUniqueEntry(parseArticle(m));
      }
    }
  }

  if (items.length > 0) {
    topicId ??= items[0].topicId;
    topicName ??= items[0].prompt;
  }

  return {
    code: toInt(json.code),
    status: toStr(json.status),
    message: toStr(json.message),
    data: {
      topicId,
      topicName,
      limit: toInt(rawData.limit),
      offset: toInt(rawData.offset),
      total: toInt(rawData.total),
      items,
      entries,
    },
  };
}

export function parseSetting(raw: unknown): SettingItem {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;
  return {
    id: toInt(json.id),
    slug: toStr(json.slug) ?? '',
    title: toStr(json.title) ?? '',
    contentHtml: toStr(json.content_html ?? json.contentHtml ?? json.content) ?? '',
    createdAt: toStr(json.created_at ?? json.createdAt),
    updatedAt: toStr(json.updated_at ?? json.updatedAt),
  };
}

export function toSafeHttpUrl(raw?: string | null): string | null {
  if (!raw || typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!trimmed) return null;
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}

export function parseAuthUserSummary(raw: unknown): AuthUserSummary {
  const json = asRecord(raw) ?? {};
  const rawAvatar = toStr(json.avatar_url ?? json.avatarUrl);
  const mustChangeRaw = json.must_change_password ?? json.mustChangePassword;
  return {
    userId: toStr(json.user_id ?? json.userId) ?? '',
    username: toStr(json.username) ?? '',
    email: toStr(json.email),
    role: toStr(json.role) ?? 'USER_ROLE',
    isActive: typeof json.is_active === 'boolean' ? json.is_active : true,
    isVerified: typeof json.is_verified === 'boolean' ? json.is_verified : false,
    mustChangePassword: typeof mustChangeRaw === 'boolean' ? mustChangeRaw : false,
    firstName: toStr(json.first_name ?? json.firstName),
    lastName: toStr(json.last_name ?? json.lastName),
    avatarUrl: toSafeHttpUrl(rawAvatar) ?? undefined,
  };
}

export function parseUserProfile(raw: unknown): UserProfile {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;
  const roles = Array.isArray(json.roles)
    ? json.roles.filter((r): r is string => typeof r === 'string')
    : [];
  const permissions = Array.isArray(json.permissions)
    ? json.permissions.filter((p): p is string => typeof p === 'string')
    : [];
  const rawAvatar = toStr(json.avatar_url ?? json.avatarUrl);
  const preferences = asRecord(json.preferences);

  return {
    id: toInt(json.id),
    userId: toStr(json.user_id ?? json.userId) ?? '',
    username: toStr(json.username) ?? '',
    email: toStr(json.email) ?? '',
    role: toStr(json.role) ?? 'USER_ROLE',
    roles,
    permissions,
    canAccessAdminPortal: Boolean(
      json.can_access_admin_portal ?? json.canAccessAdminPortal ?? false,
    ),
    isActive: typeof json.is_active === 'boolean' ? json.is_active : true,
    isVerified: typeof json.is_verified === 'boolean' ? json.is_verified : false,
    firstName: toStr(json.first_name ?? json.firstName) ?? null,
    lastName: toStr(json.last_name ?? json.lastName) ?? null,
    phoneNumber: toStr(json.phone_number ?? json.phoneNumber) ?? null,
    bio: toStr(json.bio) ?? null,
    avatarUrl: toSafeHttpUrl(rawAvatar),
    preferences,
    createdAt: toStr(json.created_at ?? json.createdAt),
    updatedAt: toStr(json.updated_at ?? json.updatedAt),
  };
}

export function parseContactMessageResponse(raw: unknown): ContactMessageResult {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;
  const serverMessage =
    nested && typeof top.message === 'string' && top.message.trim().length > 0
      ? top.message.trim()
      : undefined;

  return {
    id: toInt(json.id),
    username: toStr(json.username) ?? '',
    email: toStr(json.email) ?? '',
    title: toStr(json.title) ?? '',
    message: toStr(json.message) ?? '',
    status: toStr(json.status) ?? 'received',
    emailSent: Boolean(json.email_sent ?? json.emailSent ?? false),
    recipientEmail: toStr(json.recipient_email ?? json.recipientEmail),
    createdAt: toStr(json.created_at ?? json.createdAt),
    serverMessage,
  };
}

export function parsePublicAdSlot(raw: unknown): PublicAdSlot {
  const json = asRecord(raw) ?? {};
  const rawUnitId = toStr(json.ad_unit_id ?? json.adUnitId)?.trim();
  return {
    id: toInt(json.id) ?? 0,
    slotKey: toStr(json.slot_key ?? json.slotKey)?.trim() ?? '',
    name: toStr(json.name)?.trim() ?? '',
    placement: toStr(json.placement)?.trim() ?? '',
    adUnitId: rawUnitId && rawUnitId.length > 0 ? rawUnitId : null,
    adFormat: toStr(json.ad_format ?? json.adFormat)?.trim() || 'auto',
    adCode: toStr(json.ad_code ?? json.adCode) ?? '',
    displayOrder: toInt(json.display_order ?? json.displayOrder) ?? 0,
  };
}

export function parsePublicAdsConfig(raw: unknown): PublicAdsConfig {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;
  const rawSlots = Array.isArray(json.slots) ? json.slots : [];
  const rawPub = toStr(json.publisher_id ?? json.publisherId)?.trim();
  const slots = rawSlots
    .filter((item) => asRecord(item) !== null)
    .map(parsePublicAdSlot)
    .sort((a, b) => a.displayOrder - b.displayOrder || a.id - b.id);

  return {
    adsEnabled: Boolean(json.ads_enabled ?? json.adsEnabled ?? false),
    globalAdsEnabled: Boolean(json.global_ads_enabled ?? json.globalAdsEnabled ?? false),
    userAdsEnabled: Boolean(json.user_ads_enabled ?? json.userAdsEnabled ?? true),
    adminAdsDisabled: Boolean(json.admin_ads_disabled ?? json.adminAdsDisabled ?? false),
    publisherId: rawPub && rawPub.length > 0 ? rawPub : null,
    autoAdsEnabled: Boolean(json.auto_ads_enabled ?? json.autoAdsEnabled ?? false),
    headScriptCode: toStr(json.head_script_code ?? json.headScriptCode) ?? '',
    slots,
  };
}

export function parseUserAdPreference(raw: unknown): UserAdPreference {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;
  const rawNote = toStr(json.note)?.trim();
  return {
    userId: toStr(json.user_id ?? json.userId) ?? '',
    userAdsEnabled: Boolean(json.user_ads_enabled ?? json.userAdsEnabled ?? true),
    adminAdsDisabled: Boolean(json.admin_ads_disabled ?? json.adminAdsDisabled ?? false),
    globalAdsEnabled: Boolean(json.global_ads_enabled ?? json.globalAdsEnabled ?? true),
    effectiveAdsEnabled: Boolean(json.effective_ads_enabled ?? json.effectiveAdsEnabled ?? false),
    note: rawNote && rawNote.length > 0 ? rawNote : null,
    updatedAt: toStr(json.updated_at ?? json.updatedAt),
  };
}

function toFiniteNumber(val: unknown): number | undefined {
  if (typeof val === 'number' && Number.isFinite(val)) return val;
  if (typeof val === 'string') {
    const parsed = Number(val.trim());
    return Number.isFinite(parsed) ? parsed : undefined;
  }
  return undefined;
}

function toStringList(val: unknown): string[] {
  if (!Array.isArray(val)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const item of val) {
    if (typeof item !== 'string') continue;
    const cleaned = item.trim().replace(/\s+/g, ' ');
    if (!cleaned) continue;
    const key = cleaned.toLowerCase();
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(cleaned);
  }
  return out;
}

function toWeightRecord(val: unknown): Record<string, number> {
  const out: Record<string, number> = {};
  if (Array.isArray(val)) {
    for (const item of val) {
      if (typeof item === 'string' && item.trim()) {
        out[item.trim()] = 1;
        continue;
      }
      const rec = asRecord(item);
      if (!rec) continue;
      const label = toStr(rec.keyword ?? rec.name ?? rec.label ?? rec.source ?? rec.category ?? rec.key)?.trim();
      const score = toFiniteNumber(rec.weight ?? rec.score ?? rec.affinity ?? rec.value ?? rec.count);
      if (label && score !== undefined) {
        out[label] = score;
      }
    }
    return out;
  }

  const obj = asRecord(val);
  if (!obj) return out;
  for (const [k, v] of Object.entries(obj)) {
    const label = k.trim();
    if (!label) continue;
    const num = toFiniteNumber(v);
    if (num !== undefined) {
      out[label] = num;
    }
  }
  return out;
}

export function parseMemorySettings(raw: unknown): MemorySettings {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;

  const rawStrength = toFiniteNumber(
    json.personalization_strength ?? json.personalizationStrength,
  );
  const personalizationStrength =
    rawStrength !== undefined
      ? Math.round(Math.min(1, Math.max(0, rawStrength)) * 100) / 100
      : 0.5;

  const rawRetain = toInt(json.retain_days ?? json.retainDays);
  const retainDays =
    rawRetain !== undefined ? Math.min(365, Math.max(1, rawRetain)) : 90;

  return {
    memoryEnabled:
      typeof (json.memory_enabled ?? json.memoryEnabled) === 'boolean'
        ? Boolean(json.memory_enabled ?? json.memoryEnabled)
        : true,
    personalizationStrength,
    retainDays,
    allowCrossSession:
      typeof (json.allow_cross_session ?? json.allowCrossSession) === 'boolean'
        ? Boolean(json.allow_cross_session ?? json.allowCrossSession)
        : true,
    explicitInterests: toStringList(json.explicit_interests ?? json.explicitInterests),
    blockedTopics: toStringList(json.blocked_topics ?? json.blockedTopics),
    updatedAt: toStr(json.updated_at ?? json.updatedAt),
  };
}

export function parseMemoryProfile(raw: unknown): MemoryProfile {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;

  const interestKeywords = toWeightRecord(
    json.interest_keywords ?? json.interestKeywords,
  );
  const sourceAffinity = toWeightRecord(
    json.source_affinity ?? json.sourceAffinity,
  );
  const categoryWeights = toWeightRecord(
    json.category_weights ?? json.categoryWeights,
  );
  const timePreference = toWeightRecord(
    json.time_preference ?? json.timePreference,
  );

  const hasAnySignal =
    Object.keys(interestKeywords).length > 0 ||
    Object.keys(sourceAffinity).length > 0 ||
    Object.keys(categoryWeights).length > 0 ||
    Object.keys(timePreference).length > 0;

  return {
    hasProfile:
      typeof (json.has_profile ?? json.hasProfile) === 'boolean'
        ? Boolean(json.has_profile ?? json.hasProfile)
        : hasAnySignal,
    interestKeywords,
    sourceAffinity,
    categoryWeights,
    timePreference,
    version: toInt(json.version ?? json.profile_version ?? json.profileVersion) ?? 0,
    updatedAt: toStr(json.updated_at ?? json.updatedAt),
  };
}

export function parseMemoryStats(raw: unknown): MemoryStats {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;

  return {
    clicksLast30Days: Math.max(
      0,
      toInt(json.clicks_last_30_days ?? json.clicksLast30Days ?? json.clicks) ?? 0,
    ),
    searchesLast30Days: Math.max(
      0,
      toInt(json.searches_last_30_days ?? json.searchesLast30Days ?? json.searches) ?? 0,
    ),
    hasLongTermProfile: Boolean(
      json.has_long_term_profile ?? json.hasLongTermProfile ?? json.has_profile ?? false,
    ),
    learnedKeywordsCount: Math.max(
      0,
      toInt(json.learned_keywords_count ?? json.learnedKeywordsCount ?? json.keywords_count) ?? 0,
    ),
    profileVersion: Math.max(
      0,
      toInt(json.profile_version ?? json.profileVersion ?? json.version) ?? 0,
    ),
  };
}

export const TIME_OF_DAY_SLOTS = ['morning', 'afternoon', 'evening', 'night'] as const;
export type TimeOfDay = (typeof TIME_OF_DAY_SLOTS)[number];

export function isTimeOfDay(val: unknown): val is TimeOfDay {
  return (
    typeof val === 'string' &&
    (TIME_OF_DAY_SLOTS as readonly string[]).includes(val)
  );
}

export interface UserPromptItem {
  id: number;
  userId: string;
  timeOfDay: TimeOfDay;
  prompt: string;
  isActive: boolean;
  createdAt?: string;
  updatedAt?: string;
}

export interface UserPromptListData {
  items: UserPromptItem[];
  slots: Record<TimeOfDay, UserPromptItem | null>;
}

export interface CurrentUserPromptData {
  timeOfDay: TimeOfDay;
  timezone: string;
  prompt: UserPromptItem | null;
}

export interface UserPromptUpsertPayload {
  prompt: string;
  isActive?: boolean;
}

export interface UserPromptSlotUpsertPayload extends UserPromptUpsertPayload {
  timeOfDay: TimeOfDay;
}

export function createEmptyPromptSlots(): Record<TimeOfDay, UserPromptItem | null> {
  return {
    morning: null,
    afternoon: null,
    evening: null,
    night: null,
  };
}

export function parseUserPromptItem(raw: unknown): UserPromptItem | null {
  const top = asRecord(raw);
  if (!top) return null;
  const nested = asRecord(top.data);
  const json = nested && 'time_of_day' in nested ? nested : top;

  const rawSlot = json.time_of_day ?? json.timeOfDay;
  if (!isTimeOfDay(rawSlot)) return null;

  const promptText = toStr(json.prompt) ?? '';
  return {
    id: toInt(json.id) ?? 0,
    userId: toStr(json.user_id ?? json.userId) ?? '',
    timeOfDay: rawSlot,
    prompt: promptText,
    isActive:
      typeof (json.is_active ?? json.isActive) === 'boolean'
        ? Boolean(json.is_active ?? json.isActive)
        : true,
    createdAt: toStr(json.created_at ?? json.createdAt),
    updatedAt: toStr(json.updated_at ?? json.updatedAt),
  };
}

export function parseUserPromptList(raw: unknown): UserPromptListData {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;

  const slots = createEmptyPromptSlots();
  const items: UserPromptItem[] = [];

  const rawItems = Array.isArray(json.items) ? json.items : [];
  for (const entry of rawItems) {
    const parsed = parseUserPromptItem(entry);
    if (parsed) {
      items.push(parsed);
      slots[parsed.timeOfDay] = parsed;
    }
  }

  const rawSlots = asRecord(json.slots);
  if (rawSlots) {
    for (const slot of TIME_OF_DAY_SLOTS) {
      const parsed = parseUserPromptItem(rawSlots[slot]);
      if (parsed) {
        slots[slot] = parsed;
        if (!items.some((item) => item.timeOfDay === slot)) {
          items.push(parsed);
        }
      }
    }
  }

  return { items, slots };
}

export function parseCurrentUserPrompt(raw: unknown): CurrentUserPromptData {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;

  const rawSlot = json.time_of_day ?? json.timeOfDay;
  const timeOfDay: TimeOfDay = isTimeOfDay(rawSlot) ? rawSlot : 'morning';
  const timezone = toStr(json.timezone) ?? 'Asia/Phnom_Penh';
  const prompt = parseUserPromptItem(json.prompt);

  return {
    timeOfDay,
    timezone,
    prompt,
  };
}

export interface BotMembershipItem {
  telegramUserId: number;
  userId?: string;
  username?: string;
  firstName?: string;
  lastName?: string;
  chatId?: number;
  startParam?: string;
  status: 'joined' | 'left';
  joinedAt?: string;
  leftAt?: string;
  updatedAt?: string;
}

export interface BotStatusData {
  userId: string;
  joined: boolean;
  memberships: BotMembershipItem[];
}

export interface BotJoinData {
  redirectUrl: string;
}

export interface BotLeaveData {
  userId: string;
  removedCount: number;
  deletedMessagesCount: number;
  removed: BotMembershipItem[];
}

export function parseBotMembershipItem(raw: unknown): BotMembershipItem | null {
  const json = asRecord(raw);
  if (!json) return null;
  const telegramUserId = toInt(json.telegram_user_id ?? json.telegramUserId);
  if (telegramUserId === undefined) return null;

  const rawStatus = toStr(json.status)?.toLowerCase();
  return {
    telegramUserId,
    userId: toStr(json.user_id ?? json.userId),
    username: toStr(json.username),
    firstName: toStr(json.first_name ?? json.firstName),
    lastName: toStr(json.last_name ?? json.lastName),
    chatId: toInt(json.chat_id ?? json.chatId),
    startParam: toStr(json.start_param ?? json.startParam),
    status: rawStatus === 'left' ? 'left' : 'joined',
    joinedAt: toStr(json.joined_at ?? json.joinedAt),
    leftAt: toStr(json.left_at ?? json.leftAt),
    updatedAt: toStr(json.updated_at ?? json.updatedAt),
  };
}

export function parseBotStatus(raw: unknown): BotStatusData {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;

  const rawMemberships = Array.isArray(json.memberships) ? json.memberships : [];
  const memberships: BotMembershipItem[] = [];
  for (const item of rawMemberships) {
    const parsed = parseBotMembershipItem(item);
    if (parsed) memberships.push(parsed);
  }

  return {
    userId: toStr(json.user_id ?? json.userId) ?? '',
    joined: Boolean(json.joined),
    memberships,
  };
}

export function parseBotJoin(raw: unknown): BotJoinData {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;
  const redirectUrl =
    toStr(json.redirect_url ?? json.redirectUrl ?? json.url) ?? '';
  return { redirectUrl };
}

export function parseBotLeave(raw: unknown): BotLeaveData {
  const top = asRecord(raw) ?? {};
  const nested = asRecord(top.data);
  const json = nested ?? top;

  const rawRemoved = Array.isArray(json.removed) ? json.removed : [];
  const removed: BotMembershipItem[] = [];
  for (const item of rawRemoved) {
    const parsed = parseBotMembershipItem(item);
    if (parsed) removed.push(parsed);
  }

  return {
    userId: toStr(json.user_id ?? json.userId) ?? '',
    removedCount: toInt(json.removed_count ?? json.removedCount) ?? removed.length,
    deletedMessagesCount:
      toInt(json.deleted_messages_count ?? json.deletedMessagesCount) ?? 0,
    removed,
  };
}

export type MarketKind = 'gold' | 'crypto' | 'exchange-rates';
export type GoldMarketScope = 'world' | 'cambodia';
export type MarketNewsLang = 'all' | 'km' | 'en';

export interface GoldPriceItem {
  id: number;
  sourceName: string;
  market: string;
  purity: string;
  unit: string;
  currency: string;
  buyPrice: number | null;
  sellPrice: number | null;
  spotPrice: number | null;
  pricePerGramUsd: number | null;
  quotedAt?: string;
  scrapedAt: string;
}

export interface CryptoPriceItem {
  id: number;
  sourceName: string;
  symbol: string;
  name: string;
  priceUsd: number | null;
  priceKhr: number | null;
  change24hPct: number | null;
  marketCapUsd: number | null;
  volume24hUsd: number | null;
  quotedAt?: string;
  scrapedAt: string;
}

export interface ExchangeRateItem {
  id: number;
  sourceName: string;
  baseCurrency: string;
  targetCurrency: string;
  buyRate: number | null;
  sellRate: number | null;
  midRate: number | null;
  quotedAt?: string;
  scrapedAt: string;
}

export interface MarketNewsArticle extends ArticleData {
  marketKind: MarketKind;
  slug?: string;
  language?: string;
  scrapedAt?: string;
}

function toNullableDecimal(val: unknown): number | null {
  if (typeof val === 'number') {
    return Number.isFinite(val) ? val : null;
  }
  if (typeof val === 'string') {
    const cleaned = val.trim().replace(/,/g, '');
    if (!cleaned) return null;
    const parsed = Number(cleaned);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
}

function extractMarketArray(raw: unknown): unknown[] {
  if (Array.isArray(raw)) return raw;
  const top = asRecord(raw);
  if (!top) return [];
  if (Array.isArray(top.data)) return top.data;
  const dataRec = asRecord(top.data);
  if (dataRec && Array.isArray(dataRec.items)) return dataRec.items;
  return [];
}

export function parseGoldPriceList(raw: unknown): GoldPriceItem[] {
  const out: GoldPriceItem[] = [];
  for (const entry of extractMarketArray(raw)) {
    const json = asRecord(entry);
    if (!json) continue;
    out.push({
      id: toInt(json.id) ?? out.length + 1,
      sourceName: toStr(json.source_name ?? json.sourceName) ?? '',
      market: toStr(json.market) ?? 'world',
      purity: toStr(json.purity) ?? '',
      unit: toStr(json.unit) ?? '',
      currency: toStr(json.currency) ?? 'USD',
      buyPrice: toNullableDecimal(json.buy_price ?? json.buyPrice),
      sellPrice: toNullableDecimal(json.sell_price ?? json.sellPrice),
      spotPrice: toNullableDecimal(json.spot_price ?? json.spotPrice),
      pricePerGramUsd: toNullableDecimal(json.price_per_gram_usd ?? json.pricePerGramUsd),
      quotedAt: toStr(json.quoted_at ?? json.quotedAt),
      scrapedAt: toStr(json.scraped_at ?? json.scrapedAt) ?? '',
    });
  }
  return out;
}

export function parseCryptoPriceList(raw: unknown): CryptoPriceItem[] {
  const out: CryptoPriceItem[] = [];
  for (const entry of extractMarketArray(raw)) {
    const json = asRecord(entry);
    if (!json) continue;
    const symbol = (toStr(json.symbol) ?? '').toUpperCase();
    if (!symbol) continue;
    out.push({
      id: toInt(json.id) ?? out.length + 1,
      sourceName: toStr(json.source_name ?? json.sourceName) ?? '',
      symbol,
      name: toStr(json.name) ?? symbol,
      priceUsd: toNullableDecimal(json.price_usd ?? json.priceUsd),
      priceKhr: toNullableDecimal(json.price_khr ?? json.priceKhr),
      change24hPct: toNullableDecimal(json.change_24h_pct ?? json.change24hPct),
      marketCapUsd: toNullableDecimal(json.market_cap_usd ?? json.marketCapUsd),
      volume24hUsd: toNullableDecimal(json.volume_24h_usd ?? json.volume24hUsd),
      quotedAt: toStr(json.quoted_at ?? json.quotedAt),
      scrapedAt: toStr(json.scraped_at ?? json.scrapedAt) ?? '',
    });
  }
  return out;
}

export function parseExchangeRateList(raw: unknown): ExchangeRateItem[] {
  const out: ExchangeRateItem[] = [];
  for (const entry of extractMarketArray(raw)) {
    const json = asRecord(entry);
    if (!json) continue;
    const base = (toStr(json.base_currency ?? json.baseCurrency) ?? '').toUpperCase();
    const target = (toStr(json.target_currency ?? json.targetCurrency) ?? '').toUpperCase();
    if (!base || !target) continue;
    out.push({
      id: toInt(json.id) ?? out.length + 1,
      sourceName: toStr(json.source_name ?? json.sourceName) ?? '',
      baseCurrency: base,
      targetCurrency: target,
      buyRate: toNullableDecimal(json.buy_rate ?? json.buyRate),
      sellRate: toNullableDecimal(json.sell_rate ?? json.sellRate),
      midRate: toNullableDecimal(json.mid_rate ?? json.midRate),
      quotedAt: toStr(json.quoted_at ?? json.quotedAt),
      scrapedAt: toStr(json.scraped_at ?? json.scrapedAt) ?? '',
    });
  }
  return out;
}

export function parseMarketNewsList(
  raw: unknown,
  marketKind: MarketKind,
): MarketNewsArticle[] {
  const out: MarketNewsArticle[] = [];
  for (const entry of extractMarketArray(raw)) {
    const json = asRecord(entry);
    if (!json) continue;
    const title = toStr(json.title) ?? '';
    const url = toSafeHttpUrl(toStr(json.url)) ?? undefined;
    if (!title && !url) continue;
    out.push({
      marketKind,
      id: toInt(json.id),
      source: toStr(json.source),
      url,
      title,
      slug: toStr(json.slug),
      summary: toStr(json.summary),
      imageUrl: toSafeHttpUrl(toStr(json.image_url ?? json.imageUrl)) ?? '',
      logoUrl: toSafeHttpUrl(toStr(json.logo_url ?? json.logoUrl)) ?? undefined,
      category: toStr(json.category),
      language: toStr(json.language),
      publishedAt: toStr(json.published_at ?? json.publishedAt),
      scrapedAt: toStr(json.scraped_at ?? json.scrapedAt),
    });
  }
  return out;
}


