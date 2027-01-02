import { useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { Env } from '../core/env';

const SITE_NAME = 'Release Today';
const CANONICAL_ORIGIN = 'https://www.releasetoday.online';
const JSON_LD_SCRIPT_ID = 'release-today-route-jsonld';

const DEFAULT_KEYWORDS_EN =
  'Release Today, AI news search, breaking news, Cambodia news, Khmer news, English news, news discovery, verified news sources, AI news research agent, Khmer text to speech, Telegram news';
const DEFAULT_KEYWORDS_KM =
  'Release Today, ព័ត៌មានទាន់ហេតុការណ៍, ស្វែងរកព័ត៌មាន AI, ព័ត៌មានកម្ពុជា, ព័ត៌មានខ្មែរ, ព័ត៌មានអន្តរជាតិ, ប្រភពព័ត៌មានផ្លូវការ, ភ្នាក់ងារ AI ព័ត៌មាន, បំប្លែងអក្សរខ្មែរជាសំឡេង, Khmer news, Cambodia breaking news';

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
    const fullIndexRobots = 'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1';

    document.documentElement.lang = language;

    let meta: RouteSeoMeta;

    if (pathname === '/') {
      meta = {
        title: isKm
          ? 'Release Today – ស្វែងរកព័ត៌មាន AI និងព័ត៌មានទាន់ហេតុការណ៍'
          : 'Release Today – AI News Search & Breaking Headlines',
        description: isKm
          ? 'ស្វែងរកព័ត៌មានទាន់ហេតុការណ៍នៅកម្ពុជា និងពិភពលោក ប្រភពដៃគូផ្លូវការ និងការស្វែងរកព័ត៌មានដោយ AI ជាភាសាខ្មែរ និងអង់គ្លេសលើ Release Today។'
          : 'Discover breaking Cambodia and global news, verified media partners, and bilingual AI news search in Khmer and English on Release Today.',
        keywords: isKm ? DEFAULT_KEYWORDS_KM : DEFAULT_KEYWORDS_EN,
        robots: fullIndexRobots,
        ogType: 'website',
        canonicalPath: '/',
        pageType: 'WebPage',
        extraGraph: [
          {
            '@type': 'FAQPage',
            '@id': `${origin}/#route-faq`,
            inLanguage: language,
            mainEntity: isKm
              ? [
                  {
                    '@type': 'Question',
                    name: 'តើ Release Today ជាអ្វី?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Release Today គឺជាវេទិកាស្វែងរកព័ត៌មានដោយ AI និងតាមដានព័ត៌មានទាន់ហេតុការណ៍ជាភាសាខ្មែរ និងអង់គ្លេស ដែលប្រមូលផ្ដុំព័ត៌មានពីប្រភពដៃគូផ្លូវការ និងផ្ដល់ភ្នាក់ងារជំនួយការព័ត៌មាន AI។',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'តើ Release Today គាំទ្រភាសាអ្វីខ្លះ?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Release Today គាំទ្រពេញលេញទាំងភាសាខ្មែរ និងភាសាអង់គ្លេស សម្រាប់ការអានព័ត៌មាន ស្វែងរកព័ត៌មានដោយ AI និងបំប្លែងអក្សរខ្មែរជាសំឡេង។',
                    },
                  },
                ]
              : [
                  {
                    '@type': 'Question',
                    name: 'What is Release Today?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Release Today is a bilingual Khmer and English AI-powered news search and breaking headline discovery platform connecting readers to verified publishers.',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'Which languages does Release Today support?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Release Today fully supports both Khmer and English for reading breaking news, searching stories, running AI research briefings, and Khmer text-to-speech.',
                    },
                  },
                ],
          },
        ],
      };
    } else if (pathname === '/more') {
      meta = {
        title: isKm
          ? 'ព័ត៌មានបន្ថែម – ព័ត៌មានថ្មីៗចុងក្រោយ | Release Today'
          : 'Latest Cambodia & World Breaking News | Release Today',
        description: isKm
          ? 'តាមដានព័ត៌មានថ្មីៗ និងព័ត៌មានទាន់ហេតុការណ៍ចុងក្រោយនៅកម្ពុជា និងពិភពលោក ពីប្រភពដៃគូដែលបានផ្ទៀងផ្ទាត់ ជាមួយតំណប្រភពដើមលើ Release Today។'
          : 'Browse the live stream of breaking Cambodia and global news headlines from verified publishers with direct source attribution on Release Today.',
        keywords: isKm
          ? 'ព័ត៌មានថ្មីៗ, ព័ត៌មានទាន់ហេតុការណ៍, ព័ត៌មានកម្ពុជាថ្ងៃនេះ, ព័ត៌មានអន្តរជាតិ, ប្រភពដៃគូផ្លូវការ, Release Today'
          : 'latest Cambodia news, breaking headlines, live news feed, verified news publishers, Khmer news today, Release Today',
        robots: fullIndexRobots,
        ogType: 'website',
        canonicalPath: '/more',
        pageType: 'CollectionPage',
        breadcrumbName: isKm ? 'ព័ត៌មានបន្ថែម' : 'More News',
      };
    } else if (pathname === '/agent') {
      const agentUrl = `${origin}/agent`;
      const agentImage = `${origin}/assets/aistudio/Gemini_Generated_Image_9cedc9d94c0e4166_aa687ae6.jpeg`;
      meta = {
        title: isKm
          ? 'ភ្នាក់ងារជំនួយការព័ត៌មាន AI | Release Today'
          : 'News Assistant Agent – Verify & Brief | Release Today',
        description: isKm
          ? 'ប្រើភ្នាក់ងារ AI ដើម្បីសង្ខេបព័ត៌មានស៊ីជម្រៅ ផ្ទៀងផ្ទាត់ប្រភពច្រើន និងតាមដាននិន្នាការព័ត៌មានផ្ទាល់ជាភាសាខ្មែរ និងអង់គ្លេសលើ Release Today។'
          : 'Run multi-step AI news research, cross-source verification, and real-time trend briefings powered by live news indexing on Release Today.',
        keywords: isKm
          ? 'ភ្នាក់ងារ AI, ជំនួយការព័ត៌មាន AI, ផ្ទៀងផ្ទាត់ប្រភពព័ត៌មាន, សង្ខេបព័ត៌មានស៊ីជម្រៅ, តាមដាននិន្នាការព័ត៌មាន, News Assistant Agent, Release Today'
          : 'News Assistant Agent, AI news assistant, news verification AI, deep news briefing, source check, trend scan, bilingual Khmer English AI news, Release Today',
        imageAlt: isKm
          ? 'ភ្នាក់ងារជំនួយការព័ត៌មាន AI របស់ Release Today – សង្ខេបស៊ីជម្រៅ និងផ្ទៀងផ្ទាត់ប្រភព'
          : 'Release Today News Assistant Agent for Deep Briefings, Source Checks, and Trend Scans',
        robots: fullIndexRobots,
        ogType: 'website',
        canonicalPath: '/agent',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'ភ្នាក់ងារ AI' : 'News Assistant Agent',
        extraGraph: [
          {
            '@type': 'WebApplication',
            '@id': `${agentUrl}#app`,
            name: isKm ? 'ភ្នាក់ងារជំនួយការព័ត៌មាន AI – Release Today' : 'Release Today News Assistant Agent',
            alternateName: ['News Assistant Agent', 'ភ្នាក់ងារជំនួយការព័ត៌មាន AI'],
            url: agentUrl,
            description: isKm
              ? 'ឧបករណ៍ស្រាវជ្រាវព័ត៌មានដោយ AI ដែលគាំទ្រការសង្ខេបស៊ីជម្រៅ ការផ្ទៀងផ្ទាត់ប្រភពច្រើន និងការតាមដាននិន្នាការព័ត៌មានផ្ទាល់។'
              : 'Multi-step AI news research tool supporting Deep Briefing, Source Check, and Trend Scan across verified Khmer and English publishers.',
            applicationCategory: 'NewsApplication',
            operatingSystem: 'All',
            inLanguage: ['en', 'km'],
            isAccessibleForFree: true,
            image: agentImage,
            publisher: { '@id': `${origin}/#organization` },
            offers: {
              '@type': 'Offer',
              price: '0',
              priceCurrency: 'USD',
              availability: 'https://schema.org/InStock',
            },
            featureList: isKm
              ? [
                  'សង្ខេបព័ត៌មានស៊ីជម្រៅ (Deep Briefing) ពីប្រភពផ្លូវការ',
                  'ផ្ទៀងផ្ទាត់ប្រភពព័ត៌មានច្រើន (Source Check)',
                  'តាមដាននិន្នាការព័ត៌មានផ្ទាល់ (Trend Scan)',
                  'គាំទ្រទាំងភាសាខ្មែរ និងភាសាអង់គ្លេសដោយឥតគិតថ្លៃ',
                ]
              : [
                  'Deep Briefing synthesis grounded in live verified articles',
                  'Cross-publisher Source Check with timestamps and original links',
                  'Live Trend Scan comparing topics against breaking coverage',
                  'Full bilingual Khmer and English news research for free',
                ],
          },
          {
            '@type': 'FAQPage',
            '@id': `${agentUrl}#faq`,
            inLanguage: language,
            mainEntity: isKm
              ? [
                  {
                    '@type': 'Question',
                    name: 'តើភ្នាក់ងារជំនួយការព័ត៌មាន AI អាចធ្វើអ្វីបានខ្លះ?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'ភ្នាក់ងារ AI របស់ Release Today អាចធ្វើការសង្ខេបស៊ីជម្រៅ (Deep Briefing) ផ្ទៀងផ្ទាត់ប្រភពច្រើន (Source Check) និងតាមដាននិន្នាការព័ត៌មានផ្ទាល់ (Trend Scan) ជាភាសាខ្មែរ និងអង់គ្លេស។',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'តើព័ត៌មានដែលភ្នាក់ងារ AI បង្ហាញមានតំណប្រភពដើមដែរឬទេ?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'មាន។ រាល់ការវិភាគ និងចំណុចសង្ខេបទាំងអស់ត្រូវបានភ្ជាប់ជាមួយឈ្មោះស្ថាប័នព័ត៌មាន និងតំណផ្ទាល់ទៅកាន់អត្ថបទដើម។',
                    },
                  },
                ]
              : [
                  {
                    '@type': 'Question',
                    name: 'What modes does the Release Today News Assistant Agent support?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'The News Assistant Agent supports three modes: Deep Briefing for synthesized takeaways, Source Check for cross-publisher verification, and Trend Scan to compare topics with live breaking news.',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'Does the AI Research Agent cite original news publishers?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Yes. Every briefing and verification report includes publisher names, dates, and direct links back to the original newsroom articles.',
                    },
                  },
                ],
          },
        ],
      };
    } else if (pathname === '/for-fun') {
      const forFunUrl = `${origin}/for-fun`;
      const forFunImage = `${origin}/assets/aistudio/Gemini_Generated_Image_9cedc9d94c0e4166_aa687ae6.jpeg`;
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
        robots: fullIndexRobots,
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
            inLanguage: ['en', 'km'],
            isAccessibleForFree: true,
            image: forFunImage,
            publisher: { '@id': `${origin}/#organization` },
            offers: {
              '@type': 'Offer',
              price: '0',
              priceCurrency: 'USD',
              availability: 'https://schema.org/InStock',
            },
            featureList: isKm
              ? [
                  'បំប្លែងអក្សរខ្មែរជាសំឡេងនិយាយធម្មជាតិដោយឥតគិតថ្លៃ',
                  'ជ្រើសរើសសំឡេងស្រី និងសំឡេងប្រុសជាភាសាខ្មែរ',
                  'គាំទ្រសំឡេងរហូតដល់ ៤០ វិនាទី (៣៦០ តួអក្សរខ្មែរ)',
                  'កម្មវិធីចាក់សំឡេងជាមួយរលកសំឡេង និងល្បឿនចាក់',
                  'ទាញយកឯកសារ WAV និងចែករំលែកទៅបណ្ដាញសង្គមភ្លាមៗ',
                  'ការពារឯកជនភាព ដោយមិនរក្សាទុកប្រវត្តិសំឡេងឡើយ',
                ]
              : [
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
            inLanguage: language,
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
    } else if (pathname === '/meeting') {
      meta = {
        title: isKm
          ? 'កំណត់ត្រាសំឡេងកិច្ចប្រជុំ – បំប្លែងសំឡេងជាអត្ថបទ | Release Today'
          : 'Meeting Voice Notes – Record & Transcribe | Release Today',
        description: isKm
          ? 'ថតសំឡេងកិច្ចប្រជុំផ្ទាល់ ឬបង្ហោះឯកសារសំឡេង ដើម្បីបំប្លែងជាអត្ថបទបង្ហាញបន្តបន្ទាប់ដោយស្វ័យប្រវត្តិលើ Release Today។'
          : 'Record live meeting voice or upload audio clips and watch the extracted transcript stream in real time on Release Today.',
        keywords: isKm
          ? 'ថតសំឡេងកិច្ចប្រជុំ, បំប្លែងសំឡេងខ្មែរជាអត្ថបទ, Khmer speech to text, meeting transcription, Release Today'
          : 'meeting voice recorder, speech to text, Khmer speech to text, audio transcription, streaming transcript, Release Today',
        robots: fullIndexRobots,
        ogType: 'website',
        canonicalPath: '/meeting',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'កិច្ចប្រជុំ' : 'Meeting',
      };
    } else if (pathname === '/memory') {
      meta = {
        title: isKm
          ? 'ការចងចាំ និងការកំណត់ផ្ទាល់ខ្លួន | Release Today'
          : 'Memory & Personalization | Release Today',
        description: isKm
          ? 'គ្រប់គ្រងការកំណត់ផ្ទាល់ខ្លួន ប្រធានបទដែលចាប់អារម្មណ៍ និងទម្រង់ដែលបានរៀនរបស់អ្នកលើ Release Today។'
          : 'Manage your personalization settings, explicit interests, blocked topics, and learned reading profile on Release Today.',
        robots: 'noindex, nofollow',
        ogType: 'website',
        canonicalPath: '/memory',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'ការចងចាំ' : 'Memory',
      };
    } else if (pathname === '/markets') {
      const marketsUrl = `${origin}/markets`;
      const marketsImage = `${origin}/assets/aistudio/Gemini_Generated_Image_9cedc9d94c0e4166_aa687ae6.jpeg`;
      meta = {
        title: isKm
          ? 'ទីផ្សារ៖ មាស គ្រីបតូ និងអត្រាប្តូរប្រាក់ | Release Today'
          : 'Markets – Gold, Crypto & Exchange Rates | Release Today',
        description: isKm
          ? 'តាមដានតម្លៃមាស គ្រីបតូ អត្រាប្តូរប្រាក់ USD/KHR ក្រាហ្វប្រវត្តិ កម្មវិធីបម្លែងរូបិយប័ណ្ណ និងព័ត៌មានទីផ្សារថ្មីៗលើ Release Today។'
          : 'Track live gold prices, cryptocurrency quotes, NBC exchange rates, history charts, an FX converter, and market news on Release Today.',
        keywords: isKm
          ? 'តម្លៃមាស, តម្លៃមាសថ្ងៃនេះ, តម្លៃគ្រីបតូ, Bitcoin, អត្រាប្តូរប្រាក់, អត្រាប្តូរប្រាក់ NBC, USD ទៅ KHR, ទីផ្សារកម្ពុជា, ព័ត៌មានសេដ្ឋកិច្ច, Release Today'
          : 'gold prices, live gold price Cambodia, crypto prices, bitcoin price USD KHR, exchange rates, NBC exchange rates, USD to KHR converter, market news, Release Today',
        imageAlt: isKm
          ? 'Release Today Markets – តម្លៃមាស រូបិយប័ណ្ណគ្រីបតូ និងអត្រាប្តូរប្រាក់ផ្ទាល់'
          : 'Release Today Markets – Live Gold Prices, Crypto Quotes, and Exchange Rates',
        robots: fullIndexRobots,
        ogType: 'website',
        canonicalPath: '/markets',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'ទីផ្សារ' : 'Markets',
        extraGraph: [
          {
            '@type': 'WebApplication',
            '@id': `${marketsUrl}#app`,
            name: isKm
              ? 'ទីផ្សារ និងអត្រាប្តូរប្រាក់ – Release Today'
              : 'Release Today Markets',
            alternateName: [
              'Markets & Exchange Rates',
              'Gold, Crypto & FX Tracker',
              'ទីផ្សារ និងអត្រាប្តូរប្រាក់',
            ],
            url: marketsUrl,
            description: isKm
              ? 'ផ្ទាំងតាមដានតម្លៃមាស រូបិយប័ណ្ណគ្រីបតូ អត្រាប្តូរប្រាក់ផ្លូវការ ក្រាហ្វប្រវត្តិតម្លៃ កម្មវិធីបម្លែងរូបិយប័ណ្ណ និងព័ត៌មានសេដ្ឋកិច្ចថ្មីៗ។'
              : 'Unified market dashboard tracking live gold quotes, cryptocurrency prices in USD and KHR, official foreign exchange rates, interactive price history charts, a live FX converter, and bilingual market news.',
            applicationCategory: 'FinanceApplication',
            operatingSystem: 'All',
            inLanguage: ['en', 'km'],
            isAccessibleForFree: true,
            image: marketsImage,
            publisher: { '@id': `${origin}/#organization` },
            offers: {
              '@type': 'Offer',
              price: '0',
              priceCurrency: 'USD',
              availability: 'https://schema.org/InStock',
            },
            featureList: isKm
              ? [
                  'តម្លៃគ្រីបតូផ្ទាល់ (BTC, ETH, SOL, BNB, XRP, USDT) ជា USD និង KHR',
                  'អត្រាប្តូរប្រាក់ផ្លូវការ និងកម្មវិធីបម្លែងរូបិយប័ណ្ណរហ័ស',
                  'តម្លៃមាសពិភពលោក និងកម្ពុជា ជាមួយក្រាហ្វប្រវត្តិតម្លៃ',
                  'ព័ត៌មានមាស គ្រីបតូ និងអត្រាប្តូរប្រាក់ជាភាសាខ្មែរ និងអង់គ្លេស',
                ]
              : [
                  'Live cryptocurrency quotes (BTC, ETH, SOL, BNB, XRP, USDT) in USD and KHR',
                  'Official foreign exchange rates and live currency quick converter',
                  'World and Cambodia gold price tracking with interactive history charts',
                  'Unified bilingual Khmer and English gold, crypto, and FX news feed',
                ],
          },
          {
            '@type': 'FAQPage',
            '@id': `${marketsUrl}#faq`,
            inLanguage: language,
            mainEntity: isKm
              ? [
                  {
                    '@type': 'Question',
                    name: 'តើទំព័រទីផ្សាររបស់ Release Today បង្ហាញទិន្នន័យអ្វីខ្លះ?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'ទំព័រទីផ្សារ (/markets) បង្ហាញតម្លៃមាសពិភពលោក និងកម្ពុជា តម្លៃរូបិយប័ណ្ណគ្រីបតូជា USD និង KHR អត្រាប្តូរប្រាក់ផ្លូវការ ក្រាហ្វប្រវត្តិតម្លៃ កម្មវិធីបម្លែងរូបិយប័ណ្ណ និងព័ត៌មានទីផ្សារថ្មីៗ។',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'តើអាចបម្លែងរូបិយប័ណ្ណតាមអត្រាផ្ទាល់នៅលើ Release Today បានដែរឬទេ?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'បាន។ នៅលើផ្ទាំង Exchange Rates នៃទំព័រទីផ្សារ អ្នកអាចប្រើកម្មវិធីបម្លែងរហ័សដោយផ្អែកលើអត្រាប្តូរប្រាក់ផ្ទាល់ពីប្រភពផ្លូវការ។',
                    },
                  },
                ]
              : [
                  {
                    '@type': 'Question',
                    name: 'What market data does Release Today track on /markets?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Release Today Markets tracks live cryptocurrency prices in USD and KHR, official foreign exchange rates, world and Cambodia gold quotes, interactive price history charts, and related Khmer and English market news.',
                    },
                  },
                  {
                    '@type': 'Question',
                    name: 'Does Release Today include a live currency converter?',
                    acceptedAnswer: {
                      '@type': 'Answer',
                      text: 'Yes. The Exchange Rates tab on /markets provides an instant converter powered directly by live upstream exchange rate pairs without hardcoded mock rates.',
                    },
                  },
                ],
          },
        ],
      };
    } else if (pathname === '/settings') {
      meta = {
        title: isKm ? 'ការកំណត់ | Release Today' : 'Setting | Release Today',
        description: isKm
          ? 'គ្រប់គ្រងការកំណត់កម្មវិធី ការជូនដំណឹង និងចំណង់ចំណូលចិត្តអានរបស់អ្នកលើ Release Today។'
          : 'Manage your workspace, notification, and reading preferences on Release Today.',
        robots: 'noindex, nofollow',
        ogType: 'website',
        canonicalPath: '/settings',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'ការកំណត់' : 'Setting',
      };
    } else if (pathname === '/about') {
      const setting = settingsMap['about-us'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'អំពីយើង – បេសកកម្មព័ត៌មាន AI' : 'About Release Today – AI News Mission')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          isKm
            ? 'ស្វែងយល់អំពី Release Today បេសកកម្មសារព័ត៌មាន និងរបៀបដែលយើងភ្ជាប់អ្នកអានទៅកាន់ប្រភពព័ត៌មានផ្លូវការជាភាសាខ្មែរ និងអង់គ្លេស។'
            : 'Learn about Release Today, our editorial mission, and how we connect readers to verified newsrooms in Khmer and English.',
        ),
        keywords: isKm
          ? 'អំពី Release Today, វេទិកាព័ត៌មាន AI កម្ពុជា, បេសកកម្មព័ត៌មាន, ប្រភពព័ត៌មានផ្លូវការ'
          : 'about Release Today, Cambodia AI news platform, editorial mission, verified newsrooms',
        robots: fullIndexRobots,
        ogType: 'website',
        canonicalPath: '/about',
        pageType: 'AboutPage',
        breadcrumbName: isKm ? 'អំពីយើង' : 'About Us',
      };
    } else if (pathname === '/what-we-do') {
      const setting = settingsMap['what-we-do'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'អ្វីដែលយើងធ្វើ – ស្វែងរកព័ត៌មាន AI' : 'What We Do – AI News Discovery')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          isKm
            ? 'ស្វែងយល់ពីរបៀបដែល Release Today ប្រើប្រាស់ AI ដើម្បីស្វែងរក សង្ខេប និងភ្ជាប់អ្នកអានដោយផ្ទាល់ទៅកាន់ស្ថាប័នព័ត៌មានដើម។'
            : 'See how Release Today powers real-time AI news discovery, multi-source summaries, and direct publisher attribution.',
        ),
        keywords: isKm
          ? 'អ្វីដែលយើងធ្វើ, ស្វែងរកព័ត៌មាន AI, សង្ខេបព័ត៌មាន, ភ្ជាប់ទៅប្រភពដើម, Release Today'
          : 'what we do, AI news indexing, multi-source summaries, direct publisher attribution, Release Today',
        robots: fullIndexRobots,
        ogType: 'website',
        canonicalPath: '/what-we-do',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'អ្វីដែលយើងធ្វើ' : 'What We Do',
      };
    } else if (pathname === '/terms') {
      const setting = settingsMap['terms'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'លក្ខខណ្ឌ និងបញ្ញត្តិ' : 'Terms & Conditions')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          isKm
            ? 'អានលក្ខខណ្ឌ និងបញ្ញត្តិសម្រាប់ការប្រើប្រាស់សេវាស្វែងរកព័ត៌មាន AI និងមុខងារនានានៅលើ Release Today។'
            : 'Read the Terms and Conditions governing access to Release Today AI news search and discovery services.',
        ),
        robots: 'index, follow',
        ogType: 'website',
        canonicalPath: '/terms',
        pageType: 'WebPage',
        breadcrumbName: isKm ? 'លក្ខខណ្ឌ និងបញ្ញត្តិ' : 'Terms & Conditions',
      };
    } else if (pathname === '/privacy') {
      const setting = settingsMap['privacy'];
      meta = {
        title: `${setting?.title?.trim() || (isKm ? 'គោលការណ៍ឯកជនភាព' : 'Privacy Policy')} | ${SITE_NAME}`,
        description: stripHtmlExcerpt(
          setting?.contentHtml,
          isKm
            ? 'ស្វែងយល់អំពីរបៀបដែល Release Today ការពារទិន្នន័យគណនី ការស្វែងរក និងសិទ្ធិឯកជនភាពរបស់អ្នកប្រើប្រាស់។'
            : 'Review how Release Today collects, protects, and handles user account and search data.',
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
        title: q
          ? isKm
            ? `${q} – ស្វែងរកព័ត៌មាន | ${SITE_NAME}`
            : `${q} – News Search | ${SITE_NAME}`
          : isKm
            ? `ស្វែងរកព័ត៌មាន AI | ${SITE_NAME}`
            : `AI News Search | ${SITE_NAME}`,
        description: q
          ? isKm
            ? `លទ្ធផលស្វែងរកព័ត៌មានដោយ AI សម្រាប់ "${q}" ពីប្រភពដៃគូផ្លូវការនៅលើ Release Today។`
            : `AI-powered news search results for "${q}" from verified publishers on Release Today.`
          : isKm
            ? 'ស្វែងរកព័ត៌មានទាន់ហេតុការណ៍ និងអត្ថបទពីប្រភពផ្លូវការជាភាសាខ្មែរ និងអង់គ្លេសនៅលើ Release Today។'
            : 'Search breaking news and verified stories in Khmer and English on Release Today.',
        robots: 'noindex, follow',
        ogType: 'website',
        canonicalPath: '/search',
        pageType: 'SearchResultsPage',
        breadcrumbName: isKm ? 'លទ្ធផលស្វែងរក' : 'Search',
      };
    } else if (pathname.startsWith('/topics/')) {
      meta = {
        title: isKm ? `ប្រវត្តិប្រធានបទ | ${SITE_NAME}` : `Topic History | ${SITE_NAME}`,
        description: isKm
          ? 'ប្រវត្តិប្រធានបទស្វែងរកព័ត៌មានផ្ទាល់ខ្លួនរបស់អ្នកនៅលើ Release Today។'
          : 'Your personal saved news search topic history on Release Today.',
        robots: 'noindex, nofollow',
        ogType: 'website',
        canonicalPath: pathname,
        pageType: 'WebPage',
      };
    } else if (pathname === '/telegram-support') {
      meta = {
        title: isKm ? `Telegram Mini App | ${SITE_NAME}` : `Telegram Mini App | ${SITE_NAME}`,
        description: isKm
          ? 'ប្រើប្រាស់ Release Today ដោយផ្ទាល់នៅក្នុង Telegram Mini App ដើម្បីអាន និងស្វែងរកព័ត៌មាន។'
          : 'Run Release Today directly inside Telegram as a Mini App.',
        robots: 'noindex, follow',
        ogType: 'website',
        canonicalPath: '/telegram-support',
        pageType: 'WebPage',
      };
    } else if (pathname.startsWith('/article/')) {
      // ArticleDetailPage manages its own article-specific title, OG tags, and NewsArticle JSON-LD
      return;
    } else {
      meta = {
        title: isKm ? `រកមិនឃើញទំព័រ | ${SITE_NAME}` : `Page Not Found | ${SITE_NAME}`,
        description: isKm
          ? 'ទំព័រដែលអ្នកកំពុងស្វែងរកមិនមាននៅលើ Release Today ទេ។'
          : 'The requested page could not be found on Release Today.',
        robots: 'noindex, nofollow',
        ogType: 'website',
        canonicalPath: pathname,
        pageType: 'WebPage',
      };
    }

    const canonicalUrl = `${origin}${meta.canonicalPath}`;
    const defaultImage = `${origin}/assets/aistudio/Gemini_Generated_Image_9cedc9d94c0e4166_aa687ae6.jpeg`;
    const imageAlt =
      meta.imageAlt ||
      (isKm
        ? 'Release Today – ប្រព័ន្ធស្វែងរកព័ត៌មានដោយ AI និងព័ត៌មានទាន់ហេតុការណ៍'
        : 'Release Today – Find What Matters Now (releasetoday.online)');

    document.title = meta.title;
    setMeta('name', 'description', meta.description);
    setMeta('name', 'keywords', meta.keywords || (isKm ? DEFAULT_KEYWORDS_KM : DEFAULT_KEYWORDS_EN));
    setMeta('name', 'robots', meta.robots);
    setMeta('name', 'googlebot', meta.robots);
    setMeta('name', 'bingbot', meta.robots);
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
    setMeta('property', 'og:image:width', '2720');
    setMeta('property', 'og:image:height', '1530');
    setMeta('property', 'og:image:alt', imageAlt);

    setMeta('name', 'twitter:card', 'summary_large_image');
    setMeta('name', 'twitter:title', meta.title);
    setMeta('name', 'twitter:description', meta.description);
    setMeta('name', 'twitter:url', canonicalUrl);
    setMeta('name', 'twitter:image', defaultImage);
    setMeta('name', 'twitter:image:alt', imageAlt);

    setLink('canonical', canonicalUrl);
    setLink('alternate', canonicalUrl, { hreflang: 'en' });
    setLink('alternate', canonicalUrl, { hreflang: 'km' });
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
        speakable: {
          '@type': 'SpeakableSpecification',
          cssSelector: ['h1', 'header p', 'main h2'],
        },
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
