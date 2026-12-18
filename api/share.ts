import type { IncomingMessage, ServerResponse } from 'node:http';

const DEFAULT_UPSTREAM = 'https://news-ai-d115c798.fastapicloud.dev';
const CONTENT_SIGNAL_HEADER = 'ai-train=no, search=yes, ai-input=yes';

function prefersMarkdown(acceptHeader: string | string[] | undefined): boolean {
  const raw = Array.isArray(acceptHeader) ? acceptHeader.join(',') : acceptHeader || '';
  if (!raw.trim()) return false;
  let markdownQ = -1;
  let htmlQ = -1;
  for (const segment of raw.split(',')) {
    const trimmed = segment.trim();
    if (!trimmed) continue;
    const [rawType, ...params] = trimmed.split(';');
    const type = (rawType || '').trim().toLowerCase();
    let q = 1;
    for (const p of params) {
      const eq = p.indexOf('=');
      if (eq > 0 && p.slice(0, eq).trim().toLowerCase() === 'q') {
        const parsed = Number(p.slice(eq + 1).trim());
        q = Number.isFinite(parsed) ? Math.min(Math.max(parsed, 0), 1) : 0;
        break;
      }
    }
    if (type === 'text/markdown' || type === 'text/x-markdown') {
      markdownQ = Math.max(markdownQ, q);
    } else if (type === 'text/html' || type === 'application/xhtml+xml') {
      htmlQ = Math.max(htmlQ, q);
    }
  }
  if (markdownQ <= 0) return false;
  return htmlQ < 0 || markdownQ >= htmlQ;
}

function estimateMarkdownTokens(markdown: string): number {
  const trimmed = markdown.trim();
  return trimmed ? Math.max(1, Math.ceil(trimmed.length / 4)) : 1;
}

function sanitizeMarkdownText(raw: string | undefined | null, maxLen = 500): string {
  if (!raw || typeof raw !== 'string') return '';
  return raw
    .replace(/[\r\n\t]+/g, ' ')
    .replace(/\s{2,}/g, ' ')
    .trim()
    .slice(0, maxLen);
}
const SITE_NAME = 'Release Today';
const DEFAULT_DESCRIPTION =
  'AI-powered news search and discovery platform with real-time recommendations, topic tracking, and multi-turn conversational search.';

const CRAWLER_UA_PATTERN =
  /telegrambot|facebookexternalhit|facebot|meta-externalagent|meta-externalfetcher|twitterbot|linkedinbot|whatsapp|discordbot|slackbot|slack-imgproxy|applebot|pinterest|googlebot|google-extended|bingbot|duckduckbot|yandexbot|baiduspider|oai-searchbot|gptbot|chatgpt-user|perplexitybot|perplexity-user|claudebot|claude-searchbot|anthropic-ai|youbot|cohere-ai|ccbot|bytespider|skypeuripreview|vkshare|embedly|iframely|bitlybot|quora link preview|redditbot|snapchat|zalo|viber|kakaotalk|line\//i;

type VercelRequest = IncomingMessage & {
  query?: Record<string, unknown>;
};

interface ArticlePayload {
  id?: number;
  title?: string;
  summary?: string;
  body_text?: string;
  url?: string;
  image_url?: string;
  logo_url?: string;
  source?: string;
  author?: string;
  category?: string;
  published_at?: string;
}

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function safeJsonLd(data: Record<string, unknown>): string {
  return JSON.stringify(data)
    .replace(/</g, '\\u003c')
    .replace(/>/g, '\\u003e')
    .replace(/&/g, '\\u0026')
    .replace(/\u2028/g, '\\u2028')
    .replace(/\u2029/g, '\\u2029');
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
    if (secondOctet >= 16 && secondOctet <= 31) {
      return true;
    }
  }
  return false;
}

function resolveUpstreamBase(): URL {
  const raw = (
    process.env.NEWS_API_URL ||
    process.env.VITE_NEWS_API_URL ||
    DEFAULT_UPSTREAM
  )
    .trim()
    .replace(/\/+$/, '');

  const parsed = new URL(raw);
  if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
    throw new Error('Unsupported upstream protocol');
  }
  if (isBlockedHost(parsed.hostname)) {
    throw new Error('Blocked upstream host');
  }
  return parsed;
}

function parseSafeExternalUrl(raw?: string | null): string | null {
  if (!raw || typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!trimmed) return null;
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
      return null;
    }
    if (isBlockedHost(parsed.hostname)) {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}

function resolveSiteOrigin(req: VercelRequest): string {
  const configured = (
    process.env.SHARE_BASE_URL ||
    process.env.VITE_SHARE_BASE_URL ||
    ''
  )
    .trim()
    .replace(/\/+$/, '');

  if (configured) {
    try {
      const parsed = new URL(configured);
      if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
        return `${parsed.protocol}//${parsed.host}`;
      }
    } catch {
      // Fall through to request host header
    }
  }

  const rawHost =
    (Array.isArray(req.headers['x-forwarded-host'])
      ? req.headers['x-forwarded-host'][0]
      : req.headers['x-forwarded-host']) ||
    (Array.isArray(req.headers.host) ? req.headers.host[0] : req.headers.host) ||
    '';

  const cleanHost = rawHost.split(',')[0].trim();
  if (cleanHost && /^[a-z0-9.-]+(?::\d+)?$/i.test(cleanHost)) {
    const rawProto = Array.isArray(req.headers['x-forwarded-proto'])
      ? req.headers['x-forwarded-proto'][0]
      : req.headers['x-forwarded-proto'];
    const proto =
      rawProto?.split(',')[0].trim() === 'http' &&
      (cleanHost.startsWith('localhost') || cleanHost.startsWith('127.0.0.1'))
        ? 'http'
        : 'https';
    return `${proto}://${cleanHost}`;
  }

  return 'https://www.releasetoday.online';
}

function extractArticleId(req: VercelRequest, parsedUrl: URL): string {
  const fromSearch = parsedUrl.searchParams.get('id')?.trim();
  if (fromSearch) return fromSearch;

  if (req.query?.id) {
    const q = Array.isArray(req.query.id) ? req.query.id[0] : req.query.id;
    if (q) return String(q).trim();
  }

  const pathMatch = /^\/s\/([^/?#]+)/.exec(parsedUrl.pathname);
  if (pathMatch?.[1]) return decodeURIComponent(pathMatch[1]).trim();

  const origHeader = req.headers['x-vercel-original-url'] || req.headers['x-invoke-path'];
  const origStr = Array.isArray(origHeader) ? origHeader[0] : origHeader;
  if (typeof origStr === 'string') {
    const m = /^\/s\/([^/?#]+)/.exec(origStr);
    if (m?.[1]) return decodeURIComponent(m[1]).trim();
  }

  return '';
}

function isSocialCrawler(req: VercelRequest, parsedUrl: URL): boolean {
  if (parsedUrl.searchParams.get('preview') === '1') {
    return true;
  }
  const uaHeader = req.headers['user-agent'];
  const ua = Array.isArray(uaHeader) ? uaHeader.join(' ') : uaHeader || '';
  if (!ua) return true;

  // Human users inside Facebook/Instagram/Messenger in-app browsers should be redirected to the publisher
  if (/FBAN|FBAV|FB_IAB|Instagram/i.test(ua) && !/facebookexternalhit|facebot/i.test(ua)) {
    return false;
  }

  return CRAWLER_UA_PATTERN.test(ua);
}

function buildDescription(article: ArticlePayload): string {
  const raw =
    article.summary?.trim() ||
    article.body_text?.trim() ||
    article.title?.trim() ||
    DEFAULT_DESCRIPTION;
  const compact = raw.replace(/\s+/g, ' ').trim();
  if (compact.length <= 220) return compact;
  return `${compact.slice(0, 217).trimEnd()}…`;
}

async function fetchArticle(id: string): Promise<ArticlePayload | null> {
  const upstreamBase = resolveUpstreamBase();
  const basePath = upstreamBase.pathname.replace(/\/+$/, '');
  const targetUrl = new URL(`${basePath}/articles/${encodeURIComponent(id)}`, upstreamBase.origin);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 10_000);
  try {
    const res = await fetch(targetUrl.toString(), {
      method: 'GET',
      headers: { Accept: 'application/json' },
      signal: controller.signal,
      redirect: 'manual',
    });
    if (!res.ok) return null;
    const json = (await res.json()) as { data?: ArticlePayload } & ArticlePayload;
    const data = json && typeof json === 'object' && json.data && typeof json.data === 'object'
      ? json.data
      : json;
    if (!data || typeof data !== 'object') return null;
    return data;
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

function renderShareHtml(params: {
  siteOrigin: string;
  shareUrl: string;
  title: string;
  description: string;
  imageUrl: string;
  hasArticleImage: boolean;
  publisherUrl: string | null;
  author: string;
  source: string;
  category: string;
  publishedAt: string;
}): string {
  const {
    siteOrigin,
    shareUrl,
    title,
    description,
    imageUrl,
    hasArticleImage,
    publisherUrl,
    author,
    source,
    category,
    publishedAt,
  } = params;

  const pageTitle = `${title} | ${SITE_NAME}`;
  const twitterCard = 'summary_large_image';
  const secureImageMeta = imageUrl.startsWith('https://')
    ? `\n    <meta property="og:image:secure_url" content="${escapeHtml(imageUrl)}" />`
    : '';
  const fallbackImageMeta = !hasArticleImage
    ? `\n    <meta property="og:image:type" content="image/jpeg" />\n    <meta property="og:image:width" content="2720" />\n    <meta property="og:image:height" content="1530" />`
    : '';
  const publishedMeta = publishedAt
    ? `\n    <meta property="article:published_time" content="${escapeHtml(publishedAt)}" />`
    : '';
  const authorMeta = author
    ? `\n    <meta name="author" content="${escapeHtml(author)}" />\n    <meta property="article:author" content="${escapeHtml(author)}" />`
    : '';
  const sectionMeta = category
    ? `\n    <meta property="article:section" content="${escapeHtml(category)}" />`
    : '';

  const ldJson: Record<string, unknown> = {
    '@context': 'https://schema.org',
    '@type': 'NewsArticle',
    headline: title,
    description,
    image: [imageUrl],
    mainEntityOfPage: {
      '@type': 'WebPage',
      '@id': shareUrl,
    },
    publisher: {
      '@type': 'Organization',
      name: source || SITE_NAME,
      logo: {
        '@type': 'ImageObject',
        url: `${siteOrigin}/favicons/android-chrome-512x512.png`,
      },
    },
  };
  if (publishedAt) ldJson.datePublished = publishedAt;
  if (author) ldJson.author = { '@type': 'Organization', name: author };
  if (publisherUrl) ldJson.url = publisherUrl;

  const destination = publisherUrl || siteOrigin;
  const ctaLabel = publisherUrl ? 'Read full article at publisher' : `Open ${SITE_NAME}`;
  const docLang = /[\u1780-\u17FF]/.test(`${title} ${description}`) ? 'km' : 'en';

  return `<!doctype html>
<html lang="${docLang}">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>${escapeHtml(pageTitle)}</title>
    <meta name="description" content="${escapeHtml(description)}" />
    <link rel="canonical" href="${escapeHtml(shareUrl)}" />

    <!-- OpenGraph / Facebook / Telegram / LinkedIn / WhatsApp -->
    <meta property="og:type" content="article" />
    <meta property="og:site_name" content="${escapeHtml(SITE_NAME)}" />
    <meta property="og:url" content="${escapeHtml(shareUrl)}" />
    <meta property="og:title" content="${escapeHtml(title)}" />
    <meta property="og:description" content="${escapeHtml(description)}" />
    <meta property="og:image" content="${escapeHtml(imageUrl)}" />${secureImageMeta}${fallbackImageMeta}
    <meta property="og:image:alt" content="${escapeHtml(title)}" />${publishedMeta}${authorMeta}${sectionMeta}

    <!-- Twitter / X / Telegram Large Card -->
    <meta name="twitter:card" content="${twitterCard}" />
    <meta name="twitter:url" content="${escapeHtml(shareUrl)}" />
    <meta name="twitter:title" content="${escapeHtml(title)}" />
    <meta name="twitter:description" content="${escapeHtml(description)}" />
    <meta name="twitter:image" content="${escapeHtml(imageUrl)}" />
    <meta name="twitter:image:alt" content="${escapeHtml(title)}" />

    <link rel="icon" type="image/png" sizes="32x32" href="${escapeHtml(siteOrigin)}/favicons/favicon-32x32.png" />
    <script type="application/ld+json">${safeJsonLd(ldJson)}</script>
    <style>
      body{margin:0;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;background:#0b0b0d;color:#f4f4f6;display:flex;min-height:100vh;align-items:center;justify-content:center;padding:24px}
      .card{max-width:560px;width:100%;background:#141417;border:1px solid #27272c;border-radius:16px;overflow:hidden}
      .card img{width:100%;max-height:300px;object-fit:cover;display:block;background:#1d1d22}
      .body{padding:20px}
      .meta{font-size:12px;color:#a1a1aa;margin-bottom:8px}
      h1{margin:0 0 10px;font-size:20px;line-height:1.35}
      p{margin:0 0 18px;font-size:14px;line-height:1.6;color:#d4d4d8}
      a.btn{display:inline-block;background:#f4f4f6;color:#0b0b0d;text-decoration:none;font-weight:600;font-size:14px;padding:10px 18px;border-radius:999px}
    </style>
  </head>
  <body>
    <main class="card">
      <img src="${escapeHtml(imageUrl)}" alt="${escapeHtml(title)}" />
      <div class="body">
        <div class="meta">${escapeHtml(author || source || SITE_NAME)}</div>
        <h1>${escapeHtml(title)}</h1>
        <p>${escapeHtml(description)}</p>
        <a class="btn" href="${escapeHtml(destination)}" rel="noopener noreferrer">${escapeHtml(ctaLabel)}</a>
      </div>
    </main>
  </body>
</html>`;
}

function renderShareMarkdown(params: {
  shareUrl: string;
  title: string;
  description: string;
  bodyText: string;
  publisherUrl: string | null;
  author: string;
  source: string;
  category: string;
  publishedAt: string;
}): string {
  const meta: string[] = [];
  if (params.source) meta.push(`- **Source**: ${sanitizeMarkdownText(params.source, 160)}`);
  if (params.author && params.author !== params.source) {
    meta.push(`- **Author**: ${sanitizeMarkdownText(params.author, 160)}`);
  }
  if (params.category) meta.push(`- **Category**: ${sanitizeMarkdownText(params.category, 120)}`);
  if (params.publishedAt) {
    meta.push(`- **Published**: ${sanitizeMarkdownText(params.publishedAt, 64)}`);
  }
  meta.push(`- **Canonical URL**: ${params.shareUrl}`);
  if (params.publisherUrl) {
    meta.push(`- **Original Article**: ${params.publisherUrl}`);
  }

  const sections = [
    `# ${sanitizeMarkdownText(params.title, 300)}`,
    '',
    ...meta,
    '',
    '## Summary',
    '',
    sanitizeMarkdownText(params.description, 600),
  ];

  const cleanBody = sanitizeMarkdownText(params.bodyText, 4000);
  if (cleanBody && cleanBody !== sanitizeMarkdownText(params.description, 600)) {
    sections.push('', '## Excerpt', '', cleanBody);
  }

  sections.push('');
  return sections.join('\n');
}

export default async function handler(req: VercelRequest, res: ServerResponse): Promise<void> {
  const method = (req.method || 'GET').toUpperCase();
  if (method !== 'GET' && method !== 'HEAD') {
    res.statusCode = 405;
    res.setHeader('Content-Type', 'text/plain; charset=utf-8');
    res.end('Method Not Allowed');
    return;
  }

  const parsedUrl = new URL(req.url || '/', 'http://localhost');
  const siteOrigin = resolveSiteOrigin(req);
  const id = extractArticleId(req, parsedUrl);

  // Strict numeric article ID validation
  if (!/^\d{1,12}$/.test(id)) {
    res.statusCode = 302;
    res.setHeader('Location', `${siteOrigin}/`);
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('Vary', 'Accept, User-Agent');
    res.end();
    return;
  }

  const article = await fetchArticle(id);
  const publisherUrl = parseSafeExternalUrl(article?.url);
  const shareUrl = `${siteOrigin}/s/${id}`;
  const title = article?.title?.trim() || SITE_NAME;
  const description = article ? buildDescription(article) : DEFAULT_DESCRIPTION;

  // Content negotiation: agents requesting Accept: text/markdown receive clean article Markdown
  if (prefersMarkdown(req.headers.accept)) {
    const markdown = renderShareMarkdown({
      shareUrl,
      title,
      description,
      bodyText: article?.body_text?.trim() || '',
      publisherUrl,
      author: article?.author?.trim() || article?.source?.trim() || '',
      source: article?.source?.trim() || '',
      category: article?.category?.trim() || '',
      publishedAt: article?.published_at?.trim() || '',
    });
    res.statusCode = 200;
    res.setHeader('Content-Type', 'text/markdown; charset=utf-8');
    res.setHeader('Vary', 'Accept, User-Agent');
    res.setHeader('x-markdown-tokens', String(estimateMarkdownTokens(markdown)));
    res.setHeader('Content-Signal', CONTENT_SIGNAL_HEADER);
    res.setHeader('Cache-Control', 'public, max-age=60, s-maxage=300, stale-while-revalidate=600');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.end(method === 'HEAD' ? undefined : markdown);
    return;
  }

  const crawler = isSocialCrawler(req, parsedUrl);

  // Human visitors clicking a shared card on Telegram/Facebook/X/LinkedIn redirect straight to the publisher
  if (!crawler) {
    res.statusCode = 302;
    res.setHeader('Location', publisherUrl || `${siteOrigin}/`);
    res.setHeader('Cache-Control', 'private, no-store, max-age=0');
    res.setHeader('Vary', 'Accept, User-Agent');
    res.end();
    return;
  }

  // Social crawlers (TelegramBot, Facebook, X, LinkedIn, WhatsApp, Discord, Slack, etc.)
  // receive full SSR OpenGraph + Twitter Card + JSON-LD metadata on our site domain
  const articleImage = parseSafeExternalUrl(article?.image_url);
  const fallbackImage = `${siteOrigin}/assets/aistudio/Gemini_Generated_Image_9cedc9d94c0e4166_aa687ae6.jpeg`;
  const imageUrl = articleImage || fallbackImage;

  const html = renderShareHtml({
    siteOrigin,
    shareUrl,
    title,
    description,
    imageUrl,
    hasArticleImage: Boolean(articleImage),
    publisherUrl,
    author: article?.author?.trim() || article?.source?.trim() || '',
    source: article?.source?.trim() || '',
    category: article?.category?.trim() || '',
    publishedAt: article?.published_at?.trim() || '',
  });

  res.statusCode = 200;
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Vary', 'Accept, User-Agent');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.end(method === 'HEAD' ? undefined : html);
}
