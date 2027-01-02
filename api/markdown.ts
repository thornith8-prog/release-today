import type { IncomingMessage, ServerResponse } from 'node:http';

const DEFAULT_UPSTREAM = 'https://news-ai-d115c798.fastapicloud.dev';
const DEFAULT_SITE_ORIGIN = 'https://www.releasetoday.online';
const CONTENT_SIGNAL_HEADER = 'ai-train=no, search=yes, ai-input=yes';
const FEED_CACHE_TTL_MS = 60_000;
const PARTNERS_CACHE_TTL_MS = 120_000;
const FAST_UPSTREAM_TIMEOUT_MS = 2_200;

interface MarkdownArticle {
  id?: number;
  title?: string;
  summary?: string;
  source?: string;
  url?: string;
  published_at?: string;
  category?: string;
}

interface MarkdownPartner {
  name?: string;
  url?: string;
}

type RequestWithQuery = IncomingMessage & {
  query?: Record<string, unknown>;
};

let cachedArticles: { items: MarkdownArticle[]; fetchedAt: number } | null = null;
let cachedPartners: { items: MarkdownPartner[]; fetchedAt: number } | null = null;

function normalizeMarkdownPath(rawPath: string | undefined): string {
  if (!rawPath || typeof rawPath !== 'string') return '/';
  const withoutQuery = rawPath
    .split('?')[0]
    .split('#')[0]
    .replace(/[\x00-\x1f\x7f`]/g, '')
    .trim();
  if (!withoutQuery || withoutQuery === '/index.html') return '/';
  if (withoutQuery.includes('..') || withoutQuery.includes('\\')) return '/';
  const collapsed = `/${withoutQuery}`.replace(/\/{2,}/g, '/');
  if (collapsed.length > 1 && collapsed.endsWith('/')) {
    return collapsed.slice(0, -1);
  }
  return collapsed.slice(0, 128);
}

function estimateMarkdownTokens(markdown: string): number {
  const trimmed = markdown.trim();
  if (!trimmed) return 1;
  return Math.max(1, Math.ceil(trimmed.length / 4));
}

function sanitizeMarkdownText(raw: string | undefined | null, maxLen = 500): string {
  if (!raw || typeof raw !== 'string') return '';
  return raw
    .replace(/[\r\n\t]+/g, ' ')
    .replace(/\s{2,}/g, ' ')
    .trim()
    .slice(0, maxLen);
}

function escapeMarkdownLinkLabel(raw: string): string {
  return sanitizeMarkdownText(raw, 240).replace(/([\\[\]])/g, '\\$1');
}

function isBlockedHost(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/^\[|\]$/g, '');
  if (
    host === 'localhost' ||
    host === '127.0.0.1' ||
    host === '::1' ||
    host === '0.0.0.0' ||
    host === 'metadata.google.internal' ||
    host.startsWith('127.') ||
    host.startsWith('10.') ||
    host.startsWith('192.168.') ||
    host.startsWith('169.254.') ||
    host.startsWith('fc') ||
    host.startsWith('fd') ||
    host.startsWith('fe80:')
  ) {
    return true;
  }
  const match172 = /^172\.(\d+)\./.exec(host);
  if (match172) {
    const secondOctet = Number(match172[1]);
    if (secondOctet >= 16 && secondOctet <= 31) return true;
  }
  return false;
}

function resolveUpstreamBase(): URL | null {
  try {
    const raw = (
      process.env.NEWS_API_URL ||
      process.env.VITE_NEWS_API_URL ||
      DEFAULT_UPSTREAM
    )
      .trim()
      .replace(/\/+$/, '');
    const parsed = new URL(raw);
    if ((parsed.protocol !== 'https:' && parsed.protocol !== 'http:') || isBlockedHost(parsed.hostname)) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

function resolveSiteOrigin(req: IncomingMessage): string {
  const rawHost =
    (Array.isArray(req.headers['x-forwarded-host'])
      ? req.headers['x-forwarded-host'][0]
      : req.headers['x-forwarded-host']) ||
    (Array.isArray(req.headers.host) ? req.headers.host[0] : req.headers.host) ||
    '';

  const cleanHost = rawHost.split(',')[0].trim().toLowerCase();
  if (cleanHost === 'www.releasetoday.online' || cleanHost === 'releasetoday.online') {
    return `https://${cleanHost}`;
  }

  const configured = (
    process.env.SITE_CANONICAL_URL ||
    process.env.SHARE_BASE_URL ||
    ''
  )
    .trim()
    .replace(/\/+$/, '');

  if (configured) {
    try {
      const parsed = new URL(configured);
      if ((parsed.protocol === 'https:' || parsed.protocol === 'http:') && !isBlockedHost(parsed.hostname)) {
        return `${parsed.protocol}//${parsed.host}`;
      }
    } catch {
      // Fallback to default canonical origin
    }
  }

  return DEFAULT_SITE_ORIGIN;
}

function toSafeHttpUrl(raw?: string | null): string | null {
  if (!raw || typeof raw !== 'string') return null;
  try {
    const parsed = new URL(raw.trim());
    if ((parsed.protocol !== 'https:' && parsed.protocol !== 'http:') || isBlockedHost(parsed.hostname)) {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}

function extractRequestedPath(req: RequestWithQuery): string {
  const parsedUrl = new URL(req.url || '/', 'http://localhost');

  const queryPath =
    parsedUrl.searchParams.get('__path') ||
    parsedUrl.searchParams.get('path') ||
    (typeof req.query?.__path === 'string' ? req.query.__path : '') ||
    (typeof req.query?.path === 'string' ? req.query.path : '');

  if (queryPath.trim()) {
    return normalizeMarkdownPath(queryPath);
  }

  const originalHeader = req.headers['x-vercel-original-url'] || req.headers['x-invoke-path'];
  const originalStr = Array.isArray(originalHeader) ? originalHeader[0] : originalHeader;
  if (typeof originalStr === 'string' && originalStr.trim() && !originalStr.startsWith('/api/markdown')) {
    return normalizeMarkdownPath(originalStr);
  }

  if (!parsedUrl.pathname.startsWith('/api/markdown')) {
    return normalizeMarkdownPath(parsedUrl.pathname);
  }

  return '/';
}

async function fetchLatestArticles(limit: number): Promise<MarkdownArticle[]> {
  if (cachedArticles && Date.now() - cachedArticles.fetchedAt < FEED_CACHE_TTL_MS) {
    return cachedArticles.items.slice(0, limit);
  }

  const upstream = resolveUpstreamBase();
  if (!upstream) return [];

  const basePath = upstream.pathname.replace(/\/+$/, '');
  const articlesPath = (
    process.env.NEWS_API_ARTICLES_PATH ||
    process.env.VITE_NEWS_API_ARTICLES_PATH ||
    '/articles'
  ).trim();
  const cleanPath = articlesPath.startsWith('/') ? articlesPath : `/${articlesPath}`;
  const normalizedPath = cleanPath.endsWith('/') ? cleanPath : `${cleanPath}/`;
  const url = new URL(`${basePath}${normalizedPath}?limit=20`, upstream.origin);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), FAST_UPSTREAM_TIMEOUT_MS);
  try {
    const res = await fetch(url.toString(), {
      headers: { Accept: 'application/json' },
      signal: controller.signal,
    });
    if (!res.ok) return cachedArticles?.items.slice(0, limit) || [];
    const json = (await res.json()) as { data?: unknown };
    const items = Array.isArray(json?.data) ? (json.data as MarkdownArticle[]) : [];
    cachedArticles = { items, fetchedAt: Date.now() };
    return items.slice(0, limit);
  } catch {
    return cachedArticles?.items.slice(0, limit) || [];
  } finally {
    clearTimeout(timer);
  }
}

async function fetchPartners(): Promise<MarkdownPartner[]> {
  if (cachedPartners && Date.now() - cachedPartners.fetchedAt < PARTNERS_CACHE_TTL_MS) {
    return cachedPartners.items;
  }

  const upstream = resolveUpstreamBase();
  if (!upstream) return [];

  const basePath = upstream.pathname.replace(/\/+$/, '');
  const partnersPath = (
    process.env.NEWS_API_PARTNERS_PATH ||
    process.env.VITE_NEWS_API_PARTNERS_PATH ||
    '/partners'
  ).trim();
  const normalizedPartners = partnersPath.startsWith('/') ? partnersPath : `/${partnersPath}`;
  const url = new URL(`${basePath}${normalizedPartners}`, upstream.origin);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), FAST_UPSTREAM_TIMEOUT_MS);
  try {
    const res = await fetch(url.toString(), {
      headers: { Accept: 'application/json' },
      signal: controller.signal,
    });
    if (!res.ok) return cachedPartners?.items || [];
    const json = (await res.json()) as { data?: unknown; partners?: unknown } | unknown[];
    const list = Array.isArray(json)
      ? json
      : Array.isArray((json as { data?: unknown }).data)
        ? (json as { data: unknown[] }).data
        : Array.isArray((json as { partners?: unknown }).partners)
          ? (json as { partners: unknown[] }).partners
          : [];
    const items = list as MarkdownPartner[];
    cachedPartners = { items, fetchedAt: Date.now() };
    return items;
  } catch {
    return cachedPartners?.items || [];
  } finally {
    clearTimeout(timer);
  }
}

function formatArticleList(articles: MarkdownArticle[], siteOrigin: string): string {
  if (articles.length === 0) {
    return `_Browse the latest verified headlines on [More News](${siteOrigin}/more)._`;
  }

  const lines: string[] = [];
  for (const article of articles) {
    const title = escapeMarkdownLinkLabel(article.title || 'Untitled Story');
    const source = sanitizeMarkdownText(article.source, 120);
    const publishedAt = sanitizeMarkdownText(article.published_at, 64);
    const summary = sanitizeMarkdownText(article.summary, 280);
    const publisherUrl = toSafeHttpUrl(article.url);
    const canonicalShareUrl =
      typeof article.id === 'number' && Number.isInteger(article.id) && article.id > 0
        ? `${siteOrigin}/s/${article.id}`
        : null;

    const primaryUrl = canonicalShareUrl || publisherUrl || `${siteOrigin}/more`;
    const metaParts: string[] = [];
    if (source) metaParts.push(`Source: ${source}`);
    if (publishedAt) metaParts.push(`Published: ${publishedAt}`);
    if (canonicalShareUrl && publisherUrl) {
      metaParts.push(`[Original article](${publisherUrl})`);
    }

    lines.push(`- **[${title}](${primaryUrl})**`);
    if (metaParts.length > 0) {
      lines.push(`  - ${metaParts.join(' | ')}`);
    }
    if (summary) {
      lines.push(`  - ${summary}`);
    }
  }
  return lines.join('\n');
}

function formatPartnerList(partners: MarkdownPartner[]): string {
  const valid = partners
    .map((p) => ({
      name: escapeMarkdownLinkLabel(p.name || ''),
      url: toSafeHttpUrl(p.url),
    }))
    .filter((p) => p.name.length > 0)
    .slice(0, 24);

  if (valid.length === 0) return '';
  return valid
    .map((p) => (p.url ? `- [${p.name}](${p.url})` : `- ${p.name}`))
    .join('\n');
}

function renderNavigationFooter(siteOrigin: string): string {
  return [
    '## Navigation & Machine-Readable Resources',
    '',
    `- [Home](${siteOrigin}/)`,
    `- [Markets – Gold, Crypto & Exchange Rates](${siteOrigin}/markets)`,
    `- [More News](${siteOrigin}/more)`,
    `- [News Assistant Agent](${siteOrigin}/agent)`,
    `- [Khmer Voice Studio](${siteOrigin}/for-fun)`,
    `- [About Release Today](${siteOrigin}/about)`,
    `- [What We Do](${siteOrigin}/what-we-do)`,
    `- [Terms & Conditions](${siteOrigin}/terms)`,
    `- [Privacy Policy](${siteOrigin}/privacy)`,
    `- [LLMs Summary (llms.txt)](${siteOrigin}/llms.txt)`,
    `- [LLMs Full Guide (llms-full.txt)](${siteOrigin}/llms-full.txt)`,
    `- [XML Sitemap](${siteOrigin}/sitemap.xml)`,
  ].join('\n');
}

async function renderRouteMarkdown(routePath: string, siteOrigin: string): Promise<string> {
  if (routePath === '/') {
    const [articles, partners] = await Promise.all([
      fetchLatestArticles(10),
      fetchPartners(),
    ]);
    const partnerSection = formatPartnerList(partners);

    const sections = [
      '# Release Today — Bilingual AI News Search & Breaking Headlines',
      '',
      `Canonical URL: ${siteOrigin}/`,
      'Languages: English (`en`), Khmer (`km` / ភាសាខ្មែរ)',
      '',
      '> Release Today is a bilingual Khmer and English AI-powered news search, breaking-headline discovery, multi-source verification, and Khmer Voice Studio platform.',
      '',
      '## Latest Breaking News',
      '',
      formatArticleList(articles, siteOrigin),
      '',
    ];

    if (partnerSection) {
      sections.push('## Corporate Research (Verified Media Partners)', '', partnerSection, '');
    }

    sections.push(
      '## Core Capabilities',
      '',
      `- **Conversational AI News Search** ([${siteOrigin}/search](${siteOrigin}/search)): Search verified Khmer and English news stories with multi-turn follow-up questions.`,
      `- **Markets & Exchange Rates** ([${siteOrigin}/markets](${siteOrigin}/markets)): Live gold prices, cryptocurrency quotes (USD/KHR), official foreign exchange rates, quick currency converter, and market news.`,
      `- **News Assistant Agent** ([${siteOrigin}/agent](${siteOrigin}/agent)): Deep Briefing, Source Check, and Trend Scan modes grounded in live publisher reporting.`,
      `- **Khmer Voice Studio** ([${siteOrigin}/for-fun](${siteOrigin}/for-fun)): Free, ephemeral Khmer text-to-speech supporting Woman and Man voices up to 40 seconds with WAV download.`,
      '',
      renderNavigationFooter(siteOrigin),
      '',
    );
    return sections.join('\n');
  }

  if (routePath === '/more') {
    const articles = await fetchLatestArticles(20);
    return [
      '# More News — Latest Cambodia & Global Headlines | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/more`,
      '',
      'Continuously updated breaking news feed aggregated from verified media partners with direct publisher attribution.',
      '',
      '## Latest Stories',
      '',
      formatArticleList(articles, siteOrigin),
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/agent') {
    return [
      '# News Assistant Agent | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/agent`,
      '',
      'Multi-step AI news research workspace grounded in live verified publisher articles in Khmer and English.',
      '',
      '## Research Modes',
      '',
      '- **Deep Briefing**: Synthesizes key takeaways and context across top verified matching stories.',
      '- **Source Check**: Inspects publisher diversity, publication timestamps, and original newsroom links.',
      '- **Trend Scan**: Compares any topic against live breaking news recommendations.',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/for-fun') {
    return [
      '# Khmer Voice Studio (For Fun) | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/for-fun`,
      '',
      'Free Khmer text-to-speech studio for converting Khmer text into natural spoken audio.',
      '',
      '## Key Features',
      '',
      '- **Voices**: Supports both Woman and Man Khmer voices.',
      '- **Duration**: Up to 40 seconds (~360 Khmer characters) per generation.',
      '- **Playback & Export**: Interactive waveform player with speed control (0.75x–1.5x), local WAV download, and social sharing.',
      '- **Privacy-First**: Strictly ephemeral—no generated audio clips or text prompts are saved.',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/markets') {
    return [
      '# Markets — Gold, Crypto & Exchange Rates | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/markets`,
      '',
      'Unified live dashboard tracking gold prices, cryptocurrency quotes in USD and KHR, official foreign exchange rates, interactive price history charts, a quick FX converter, and bilingual market news.',
      '',
      '## Sections',
      '',
      '- **Overview**: Snapshot cards for gold, cryptocurrency, and foreign exchange markets plus latest market headlines.',
      '- **Gold**: World and Cambodia gold quotes with historical chart view and gold news.',
      '- **Crypto**: Sortable live cryptocurrency prices in USD and KHR with 24h change, market cap, volume, and interactive history chart.',
      '- **Exchange Rates**: Official FX pairs, live currency quick converter (using live upstream rates only), and historical rate charts.',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/about') {
    return [
      '# About Us | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/about`,
      '',
      'Release Today is a bilingual Khmer and English AI news discovery platform built to help readers quickly find accurate, verified reporting across Cambodia, Southeast Asia, and international media.',
      '',
      '## Editorial Principles',
      '',
      '- **Publisher Attribution First**: Every headline, summary, and research briefing cites and links directly back to the original newsroom.',
      '- **Bilingual Accessibility**: Designed from the ground up for Khmer (ភាសាខ្មែរ) and English readers.',
      '- **Free Access**: News discovery, AI search, research briefings, and Khmer Voice Studio are free to use.',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/what-we-do') {
    return [
      '# What We Do | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/what-we-do`,
      '',
      'Release Today indexes breaking stories from verified news partners, structures concise summaries, enables conversational AI search, and connects readers directly to original publisher articles.',
      '',
      '## How It Works',
      '',
      '1. **Verified Partner Indexing**: Real-time ingestion from trusted Cambodia and global publishers.',
      '2. **Conversational Discovery**: Natural-language search in Khmer and English with multi-turn refinement.',
      '3. **Direct Publisher Handoff**: Canonical links (`/s/{id}`) preserve clean previews while sending readers directly to the original publisher.',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/terms') {
    return [
      '# Terms & Conditions | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/terms`,
      '',
      'By accessing Release Today, you agree to use the platform for lawful personal or informational purposes and to respect original publisher copyrights and attribution.',
      '',
      '- Content summaries link directly to third-party newsrooms, which retain full ownership of their reporting.',
      '- Automated agents must respect `robots.txt` and Content Signals (`ai-train=no, search=yes, ai-input=yes`).',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/privacy') {
    return [
      '# Privacy Policy | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/privacy`,
      '',
      'Release Today respects reader privacy across browsing, optional account sign-in, and Khmer Voice Studio.',
      '',
      '- Public news browsing and AI search do not require an account.',
      '- Khmer Voice Studio (`/for-fun`) is ephemeral and does not store text prompts or generated audio history.',
      '- Optional signed-in accounts allow users to save search topics, preferences, and private workspace data under their control.',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (routePath === '/search') {
    return [
      '# AI News Search | Release Today',
      '',
      `Canonical URL: ${siteOrigin}/search`,
      '',
      'Bilingual Khmer and English conversational AI news search across verified media partners.',
      '',
      `- Browse live breaking stories at [More News](${siteOrigin}/more).`,
      `- Run structured multi-source briefings with the [News Assistant Agent](${siteOrigin}/agent).`,
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  if (
    routePath === '/topics' ||
    routePath.startsWith('/topics/') ||
    routePath === '/memory' ||
    routePath === '/profile' ||
    routePath === '/settings' ||
    routePath === '/meeting' ||
    routePath === '/telegram-support'
  ) {
    return [
      '# Release Today — Private Workspace Route',
      '',
      `Requested Path: \`${routePath}\``,
      '',
      'This route is an interactive or account-scoped workspace view and is not exposed as public Markdown content.',
      '',
      renderNavigationFooter(siteOrigin),
      '',
    ].join('\n');
  }

  return [
    '# Release Today',
    '',
    `Canonical URL: ${siteOrigin}${routePath}`,
    '',
    'Release Today is a bilingual Khmer and English AI-powered news search, breaking-headline discovery, and Khmer Voice Studio platform.',
    '',
    renderNavigationFooter(siteOrigin),
    '',
  ].join('\n');
}

export default async function handler(req: RequestWithQuery, res: ServerResponse): Promise<void> {
  const method = (req.method || 'GET').toUpperCase();
  if (method !== 'GET' && method !== 'HEAD') {
    res.statusCode = 405;
    res.setHeader('Content-Type', 'text/plain; charset=utf-8');
    res.end('Method Not Allowed');
    return;
  }

  const siteOrigin = resolveSiteOrigin(req);
  const routePath = extractRequestedPath(req);
  const markdown = await renderRouteMarkdown(routePath, siteOrigin);
  const tokenCount = estimateMarkdownTokens(markdown);

  res.statusCode = 200;
  res.setHeader('Content-Type', 'text/markdown; charset=utf-8');
  res.setHeader('Vary', 'Accept');
  res.setHeader('x-markdown-tokens', String(tokenCount));
  res.setHeader('Content-Signal', CONTENT_SIGNAL_HEADER);
  res.setHeader('Cache-Control', 'public, max-age=60, s-maxage=300, stale-while-revalidate=600');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.end(method === 'HEAD' ? undefined : markdown);
}
