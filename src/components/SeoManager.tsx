import { useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { Env } from '../core/env';

const SITE_NAME = 'Release Today';
const CANONICAL_ORIGIN = 'https://www.releasetoday.online';
const JSON_LD_SCRIPT_ID = 'release-today-route-jsonld';
const DEFAULT_KEYWORDS =
  'Release Today, AI news search, breaking news, Cambodia news, Khmer news, English news, news discovery, verified news sources, AI news research agent, Telegram news';

interface RouteSeoMeta {
  title: string;
  description: string;
  keywords?: string;
  imageAlt?: string;
  robots: string;
  ogType: 'website' | 'article';
  canonicalPath: string;
  pageType: string;
  breadcrumbName?: string;
  extraGraph?: Array<Record<string, unknown>>;
}

function setMeta(attr: 'name' | 'property' | 'itemprop', key: string, content: string): void {
  let el = document.head.querySelector<HTMLMetaElement>(`meta[${attr}="${key}"]`);
  if (!el) {
    el = document.createElement('meta');
    el.setAttribute(attr, key);
    document.head.appendChild(el);
  }
  el.setAttribute('content', content);
}

function setLink(rel: string, href: string, extra?: Record<string, string>): void {
  const extraSelector = extra
    ? Object.entries(extra)
        .map(([k, v]) => `[${k}="${v}"]`)
        .join('')
    : '';
  let el = document.head.querySelector<HTMLLinkElement>(`link[rel="${rel}"]${extraSelector}`);
  if (!el) {
    el = document.createElement('link');
    el.setAttribute('rel', rel);
    if (extra) {
      for (const [k, v] of Object.entries(extra)) {
        el.setAttribute(k, v);
      }
    }
    document.head.appendChild(el);
  }
  el.setAttribute('href', href);
}

function setRouteJsonLd(payload: Record<string, unknown>): void {
  let script = document.getElementById(JSON_LD_SCRIPT_ID) as HTMLScriptElement | null;
  if (!script) {
    script = document.createElement('script');
    script.id = JSON_LD_SCRIPT_ID;
    script.type = 'application/ld+json';
    document.head.appendChild(script);
  }
  script.textContent = JSON.stringify(payload);
}

function stripHtmlExcerpt(html?: string, fallback = ''): string {
  if (!html) return fallback;
  const plain = html
    .replace(/<[^>]+>/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
  if (!plain) return fallback;
  return plain.length <= 160 ? plain : `${plain.slice(0, 157).trimEnd()}…`;
}

export function SeoManager() {
  const location = useLocation();
  const { language, settingsMap } = useApp();

  useEffect(() => {
    const runtimeOrigin = Env.shareBaseUrl.replace(/\/+$/, '');
    const origin =
      runtimeOrigin.includes('releasetoday.online') || runtimeOrigin.includes('release-today.vercel.app')
        ? CANONICAL_ORIGIN
        : runtimeOrigin || CANONICAL_ORIGIN;
    const pathname = location.pathname;
    const isKm = language === 'km';

    document.documentElement.lang = language;

    let meta: RouteSeoMeta;

    if (pathname === '/') {
      meta = {
        title: isKm
          ? 'Release Today – ស្វែងរកព័ត៌មាន AI និងព័ត៌មានទាន់ហេតុការណ៍'
          : 'Release Today – AI News Search & Breaking Headlines',
        description: isKm
          ? 'ស្វែងរកព័ត៌មានទាន់ហេតុការណ៍ ប្រភពដៃគូដែលបានផ្ទៀងផ្ទាត់ និងការស្វែងរកព័ត៌មានដោយ AI ជាភាសាខ្មែរ និងអង់គ្លេសនៅលើ Release Today។'
          : 'Discover breaking stories, verified media partners, and conversational AI news search in Khmer and English with Release Today.',
        robots: 'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1',
        ogType: 'website',
        canonicalPath: '/',
        pageType: 'WebPage',
      };
    } else if (pathname === '/more') {
      meta = {
        title: isKm
          ? 'ព័ត៌មានបន្ថែម – ព័ត៌មានថ្មីៗចុងក្រោយ | Release Today'
          : 'Latest News & Breaking Headlines Feed | Release Today',
        description: isKm
          ? 'តាមដានព័ត៌មានថ្មីៗ និងព័ត៌មានទាន់ហេតុការណ៍ចុងក្រោយពីប្រភពព័ត៌មានគួរឱ្យទុកចិត្តនៅកម្ពុជា និងជុំវិញពិភពលោក។'
          : 'Browse the full continuously updated stream of breaking Cambodia and global news articles from verified publishers on Release Today.',
        robots: 'index, follow, max-image-preview:large, max-snippet:-1',
        ogType: 'website',
        canonicalPath: '/more',
        pageType: 'CollectionPage',
        breadcrumbName: isKm ? 'ព័ត៌មានបន្ថែម' : 'More News',
      };
    } else if (pathname === '/agent') {
      meta = {
        title: isKm
          ? 'ភ្នាក់ងារស្រាវជ្រាវព័ត៌មាន AI | Release Today'
          : 'AI News Research Agent – Deep Briefings & Source Check | Release Today',
        description: isKm
          ? 'ប្រើប្រាស់ភ្នាក់ងារ AI ដើម្បីស្រាវជ្រាវព័ត៌មាន ផ្ទៀងផ្ទាត់ប្រភពច្រើន និងតាមដាននិន្នាការព័ត៌មានផ្ទាល់។'
          : 'Run multi-step AI news research, cross-source verification, and real-time trend briefings powered by live news indexing on Release Today.',
        robots: 'index, follow, max-image-preview:large, max-snippet:-1',
        ogType: 'website',
        canonicalPath: '/agent',
        pageType: 'WebApplication',
        breadcrumbName: isKm ? 'ភ្នាក់ងារ AI' : 'News Research Agent',
      };
    } else if (pathname === '/for-fun') {
      const forFunUrl = `${origin}/for-fun`;
      const forFunImage = `${origin}/og-preview.jpg`;
      meta = {
        title: isKm
          ? 'បំប្លែងអក្សរខ្មែរជាសំឡេង – Khmer Voice | Release Today'
          : 'Khmer Text to Speech – Free AI Voice Studio | Release Today',
        description: isKm
          ? 'បំប្លែងអក្សរខ្មែរជាសំឡេងស្រី ឬប្រុសធម្មជាតិដល់ ៤០ វិនាទីដោយឥតគិតថ្លៃ។ ចាក់ស្ដាប់ ទាញយក WAV ឬចែករំលែកភ្លាមៗនៅលើ Release Today ដោយមិនរក្សាទុកប្រវត្តិ។'
          : 'Turn Khmer text into natural Woman or Man speech up to 40s for free. Play, download WAV audio, or share instantly on Release Today with zero history saved.',
        keywords: isKm
          ? 'បំប្លែងអក្សរខ្មែរជាសំឡេង, សំឡេងខ្មែរ AI, Khmer text to speech, Khmer TTS, សំឡេងស្រីខ្មែរ, សំឡេងប្រុសខ្មែរ, Khmer voice generator, Release Today For Fun'
          : 'Khmer text to speech, Khmer TTS, free Khmer voice generator, Khmer AI voice, Woman and Man Khmer voice, បំប្លែងអក្សរខ្មែរជាសំឡេង, Release Today For Fun',
        imageAlt: isKm
          ? 'Release Today Khmer Voice Studio – កម្មវិធីបំប្លែងអក្សរខ្មែរជាសំឡេងស្រី និងប្រុសដោយឥតគិតថ្លៃ'
          : 'Release Today Khmer Voice Studio – Free Khmer Text to Speech with Woman and Man Voices',
        robots: 'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1',
        ogType: 'website',
        canonicalPath: '/for-fun',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'សម្រាប់ភាពសប្បាយ – សំឡេងខ្មែរ' : 'For Fun – Khmer Voice Studio',
        extraGraph: [
          {
            '@type': 'WebApplication',
            '@id': `${forFunUrl}#app`,
            name: isKm ? 'កម្មវិធីបំប្លែងអក្សរខ្មែរជាសំឡេង – Release Today' : 'Release Today Khmer Voice Studio',
            alternateName: ['Khmer Text to Speech', 'Khmer TTS Studio', 'បំប្លែងអក្សរខ្មែរជាសំឡេង'],
            url: forFunUrl,
            description: isKm
              ? 'ឧបករណ៍បំប្លែងអក្សរខ្មែរជាសំឡេងស្រី ឬប្រុសធម្មជាតិដល់ ៤០ វិនាទី ដោយអាចចាក់ស្ដាប់ ទាញយកឯកសារ WAV និងចែករំលែកទៅបណ្ដាញសង្គមភ្លាមៗ។'
              : 'Free interactive Khmer text-to-speech voice studio with Woman and Man voices, 40-second speech synthesis, waveform playback, instant WAV download, and social sharing.',
            applicationCategory: 'MultimediaApplication',
            operatingSystem: 'All',
            browserRequirements: 'Requires JavaScript and HTML5 Web Audio API',
            inLanguage: ['km', 'en'],
            isAccessibleForFree: true,
            image: forFunImage,
            publisher: { '@id': `${origin}/#organization` },
            offers: {
              '@type': 'Offer',
              price: '0',
              priceCurrency: 'USD',
              availability: 'https://schema.org/InStock',
            },
            featureList: [
              'Natural Khmer Text-to-Speech synthesis',
              'Choice of Woman and Man Khmer voices',
              'Up to 40-second spoken audio clips (360 Khmer characters)',
              'Interactive audio waveform player with playback speed controls',
              'Instant WAV audio download and social media sharing',
              'Privacy-first with zero voice history saved',
            ],
          },
          {
            '@type': 'FAQPage',
            '@id': `${forFunUrl}#faq`,
            mainEntity: isKm
              ? [
                  {
                    '@type': 'Question',
                    name: 'តើធ្វើដូចម្ដេចដើម្បីបំប្លែងអក្សរខ្មែរជាសំឡេងនៅលើ Release Today?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'វាយ ឬបិទភ្ជាប់អក្សរខ្មែរដល់ ៣៦០ តួអក្សរ (ប្រហែល ៤០ វិនាទី) ជ្រើសរើសសំឡេងស្រី ឬប្រុស រួចចុចប៊ូតុងបង្កើតសំឡេង ដើម្បីចាក់ស្ដាប់ ទាញយកជាឯកសារ WAV ឬចែករំលែកភ្លាមៗ។',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'តើអាចជ្រើសរើសសំឡេងស្រី និងសំឡេងប្រុសបានដែរឬទេ?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'បាន។ កម្មវិធី Khmer Voice Studio គាំទ្រទាំងសំឡេងស្រី និងសំឡេងប្រុសជាភាសាខ្មែរ ហើយអ្នកអាចប្ដូរសំឡេងបានគ្រប់ពេលដោយឥតគិតថ្លៃ។',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'តើប្រព័ន្ធរក្សាទុកអត្ថបទ ឬប្រវត្តិសំឡេងដែលបានបង្កើតដែរឬទេ?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'ទេ។ មុខងារ For Fun នេះមិនរក្សាទុកប្រវត្តិសំឡេង ឬអត្ថបទរបស់អ្នកឡើយ សំឡេងត្រូវបានបង្កើតសម្រាប់ការប្រើប្រាស់បណ្ដោះអាសន្នប៉ុណ្ណោះ។',
                    },
                  },
                ]
              : [
                  {
                    '@type': 'Question',
                    name: 'How do I convert Khmer text to speech on Release Today?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Type or paste up to 360 Khmer characters (up to 40 seconds of speech), pick the Woman or Man voice, and click Generate Voice to play, download a WAV file, or share immediately.',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'Can I choose between a Woman and Man Khmer voice?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Yes. Khmer Voice Studio lets you switch freely between Woman and Man Khmer voices before generating your spoken audio clip.',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'Does Release Today save my text or generated voice history?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'No. For Fun is built strictly for temporary play and sharing, with zero voice clips or text prompts saved to any history.',
                    },
                  },
                ],
          },
        ],
      };
    } else if (pathname === '/about') {
      const setting = settingsMap['about-us'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'អំពីយើង' : 'About Us')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          'Learn about Release Today, our editorial mission, and how we connect readers to verified newsrooms in Khmer and English.',
        ),
        robots: 'index, follow',
        ogType: 'website',
        canonicalPath: '/about',
        pageType: 'AboutPage',
        breadcrumbName: isKm ? 'អំពីយើង' : 'About Us',
      };
    } else if (pathname === '/what-we-do') {
      const setting = settingsMap['what-we-do'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'អ្វីដែលយើងធ្វើ' : 'What We Do')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          'See how Release Today powers real-time AI news discovery, multi-source summaries, and direct publisher attribution.',
        ),
        robots: 'index, follow',
        ogType: 'website',
        canonicalPath: '/what-we-do',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'អ្វីដែលយើងធ្វើ' : 'What We Do',
      };
    } else if (pathname === '/terms') {
      const setting = settingsMap['term-and-condition'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'លក្ខខណ្ឌ និងបញ្ញត្តិ' : 'Terms & Conditions')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          'Read the Terms and Conditions governing access to Release Today AI news search and discovery services.',
        ),
        robots: 'index, follow',
        ogType: 'website',
        canonicalPath: '/terms',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'លក្ខខណ្ឌ និងបញ្ញត្តិ' : 'Terms & Conditions',
      };
    } else if (pathname === '/privacy') {
      const setting = settingsMap['privacy-and-policy'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'គោលការណ៍ឯកជនភាព' : 'Privacy Policy')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          'Review how Release Today collects, protects, and handles user account and search data.',
        ),
        robots: 'index, follow',
        ogType: 'website',
        canonicalPath: '/privacy',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'គោលការណ៍ឯកជនភាព' : 'Privacy Policy',
      };
    } else if (pathname === '/search') {
      const params = new URLSearchParams(location.search);
      const q = params.get('q')?.trim();
      meta = {
        title: q ? `${q} – News Search | ${SITE_NAME}` : `News Search | ${SITE_NAME}`,
        description: q
          ? `AI-powered news search results for "${q}" from verified publishers on Release Today.`
          : 'Search breaking news and verified stories in Khmer and English on Release Today.',
        robots: 'noindex, follow',
        ogType: 'website',
        canonicalPath: '/search',
        pageType: 'SearchResultsPage',
        breadcrumbName: isKm ? 'លទ្ធផលស្វែងរក' : 'Search',
      };
    } else if (pathname.startsWith('/topics/')) {
      meta = {
        title: `Topic History | ${SITE_NAME}`,
        description: 'Your personal saved news search topic history on Release Today.',
        robots: 'noindex, nofollow',
        ogType: 'website',
        canonicalPath: pathname,
        pageType: 'WebPage',
      };
    } else if (pathname === '/telegram-support') {
      meta = {
        title: `Telegram Mini App | ${SITE_NAME}`,
        description: 'Run Release Today directly inside Telegram as a Mini App.',
        robots: 'noindex, follow',
        ogType: 'website',
        canonicalPath: '/telegram-support',
        pageType: 'WebPage',
      };
    } else if (pathname.startsWith('/article/')) {
      // ArticleDetailPage manages its own article-specific title/OG tags
      return;
    } else {
      meta = {
        title: `Page Not Found | ${SITE_NAME}`,
        description: 'The requested page could not be found on Release Today.',
        robots: 'noindex, nofollow',
        ogType: 'website',
        canonicalPath: pathname,
        pageType: 'WebPage',
      };
    }

    const canonicalUrl = `${origin}${meta.canonicalPath}`;
    const defaultImage = `${origin}/og-preview.jpg`;
    const imageAlt =
      meta.imageAlt ||
      (isKm
        ? 'Release Today – ប្រព័ន្ធស្វែងរកព័ត៌មានដោយ AI និងព័ត៌មានទាន់ហេតុការណ៍'
        : 'Release Today AI News Search Engine connecting verified breaking news headlines');

    document.title = meta.title;
    setMeta('name', 'description', meta.description);
    setMeta('name', 'keywords', meta.keywords || DEFAULT_KEYWORDS);
    setMeta('name', 'robots', meta.robots);
    setMeta('name', 'googlebot', meta.robots);
    setMeta('itemprop', 'name', meta.title);
    setMeta('itemprop', 'description', meta.description);
    setMeta('itemprop', 'image', defaultImage);

    setMeta('property', 'og:type', meta.ogType);
    setMeta('property', 'og:site_name', SITE_NAME);
    setMeta('property', 'og:title', meta.title);
    setMeta('property', 'og:description', meta.description);
    setMeta('property', 'og:url', canonicalUrl);
    setMeta('property', 'og:locale', isKm ? 'km_KH' : 'en_US');
    setMeta('property', 'og:locale:alternate', isKm ? 'en_US' : 'km_KH');
    setMeta('property', 'og:image', defaultImage);
    setMeta('property', 'og:image:secure_url', defaultImage);
    setMeta('property', 'og:image:type', 'image/jpeg');
    setMeta('property', 'og:image:width', '1200');
    setMeta('property', 'og:image:height', '630');
    setMeta('property', 'og:image:alt', imageAlt);

    setMeta('name', 'twitter:card', 'summary_large_image');
    setMeta('name', 'twitter:title', meta.title);
    setMeta('name', 'twitter:description', meta.description);
    setMeta('name', 'twitter:url', canonicalUrl);
    setMeta('name', 'twitter:image', defaultImage);
    setMeta('name', 'twitter:image:alt', imageAlt);

    setLink('canonical', canonicalUrl);
    setLink('alternate', canonicalUrl, { hreflang: 'km' });
    setLink('alternate', canonicalUrl, { hreflang: 'en' });
    setLink('alternate', canonicalUrl, { hreflang: 'x-default' });

    const graph: Array<Record<string, unknown>> = [
      {
        '@type': meta.pageType,
        '@id': `${canonicalUrl}#webpage`,
        url: canonicalUrl,
        name: meta.title,
        description: meta.description,
        inLanguage: language,
        isPartOf: { '@id': `${origin}/#website` },
      },
    ];

    if (meta.breadcrumbName) {
      graph.push({
        '@type': 'BreadcrumbList',
        itemListElement: [
          {
            '@type': 'ListItem',
            position: 1,
            name: SITE_NAME,
            item: `${origin}/`,
          },
          {
            '@type': 'ListItem',
            position: 2,
            name: meta.breadcrumbName,
            item: canonicalUrl,
          },
        ],
      });
    }

    if (meta.extraGraph?.length) {
      graph.push(...meta.extraGraph);
    }

    setRouteJsonLd({
      '@context': 'https://schema.org',
      '@graph': graph,
    });
  }, [language, location.pathname, location.search, settingsMap]);

  return null;
}
