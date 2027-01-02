import { Suspense, lazy, useEffect } from 'react';
import { SpeedInsights } from '@vercel/speed-insights/react';
import {
  BrowserRouter,
  Route,
  Routes,
  matchPath,
  useLocation,
  useNavigate,
  useParams,
} from 'react-router-dom';
import { AppProvider } from './context/AppContext';
import { AnalyticsTracker } from './components/AnalyticsTracker';
import { AppShell } from './components/AppShell';
import { SeoManager } from './components/SeoManager';
import { SplashScreen } from './components/SplashScreen';
import { HomePage } from './pages/HomePage';

const MorePage = lazy(() =>
  import('./pages/MorePage').then((m) => ({ default: m.MorePage })),
);
const AgentPage = lazy(() =>
  import('./pages/AgentPage').then((m) => ({ default: m.AgentPage })),
);
const MarketsPage = lazy(() =>
  import('./pages/MarketsPage').then((m) => ({ default: m.MarketsPage })),
);
const ForFunPage = lazy(() =>
  import('./pages/ForFunPage').then((m) => ({ default: m.ForFunPage })),
);
const MeetingPage = lazy(() =>
  import('./pages/MeetingPage').then((m) => ({ default: m.MeetingPage })),
);
const MemoryPage = lazy(() =>
  import('./pages/MemoryPage').then((m) => ({ default: m.MemoryPage })),
);
const SettingPage = lazy(() =>
  import('./pages/SettingPage').then((m) => ({ default: m.SettingPage })),
);
const ResultsPage = lazy(() =>
  import('./pages/ResultsPage').then((m) => ({ default: m.ResultsPage })),
);
const ArticleDetailPage = lazy(() =>
  import('./pages/ArticleDetailPage').then((m) => ({ default: m.ArticleDetailPage })),
);
const TelegramSupportPage = lazy(() =>
  import('./pages/TelegramSupportPage').then((m) => ({ default: m.TelegramSupportPage })),
);
const NotFoundPage = lazy(() =>
  import('./pages/NotFoundPage').then((m) => ({ default: m.NotFoundPage })),
);
const AboutPage = lazy(() =>
  import('./pages/SettingsPages').then((m) => ({ default: m.AboutPage })),
);
const WhatWeDoPage = lazy(() =>
  import('./pages/SettingsPages').then((m) => ({ default: m.WhatWeDoPage })),
);
const TermPage = lazy(() =>
  import('./pages/SettingsPages').then((m) => ({ default: m.TermPage })),
);
const PrivacyPage = lazy(() =>
  import('./pages/SettingsPages').then((m) => ({ default: m.PrivacyPage })),
);
const AuthCallbackPage = lazy(() =>
  import('./pages/AuthCallbackPage').then((m) => ({ default: m.AuthCallbackPage })),
);

function RouteLoadingFallback() {
  return (
    <div className="flex h-full w-full items-center justify-center p-6">
      <div
        aria-label="Loading"
        className="h-6 w-6 animate-spin rounded-full border-2 border-[var(--color-line)] border-t-[var(--color-accent)]"
      />
    </div>
  );
}

function isTelegramParam(segment: string): boolean {
  return segment.startsWith('tgWebApp') && segment.includes('=');
}

function sanitizeTelegramLocation(rawLocation: string): string | null {
  if (!rawLocation.includes('tgWebApp')) return null;
  let value = rawLocation;
  let modified = false;

  const hashIdx = value.indexOf('#tgWebApp');
  if (hashIdx !== -1 && isTelegramParam(value.slice(hashIdx + 1))) {
    value = value.slice(0, hashIdx);
    modified = true;
  }

  const withoutSlash = value.startsWith('/') ? value.slice(1) : value;
  if (isTelegramParam(withoutSlash)) {
    return '/';
  }

  const qIdx = value.indexOf('?');
  const ampIdx = value.indexOf('&tgWebApp');
  if (
    ampIdx !== -1 &&
    (qIdx === -1 || ampIdx < qIdx) &&
    isTelegramParam(value.slice(ampIdx + 1))
  ) {
    value = value.slice(0, ampIdx);
    if (!value) return '/';
    return value.startsWith('/') ? value : `/${value}`;
  }

  if (qIdx !== -1) {
    const pathPart = value.slice(0, qIdx);
    const queryPart = value.slice(qIdx + 1);
    const kept: string[] = [];
    for (const seg of queryPart.split('&')) {
      if (isTelegramParam(seg)) {
        modified = true;
      } else if (seg.length > 0) {
        kept.push(seg);
      }
    }
    if (!modified) return null;
    const normalizedPath = !pathPart
      ? '/'
      : pathPart.startsWith('/')
        ? pathPart
        : `/${pathPart}`;
    return kept.length === 0 ? normalizedPath : `${normalizedPath}?${kept.join('&')}`;
  }

  if (!modified) return null;
  if (!value) return '/';
  return value.startsWith('/') ? value : `/${value}`;
}

function KeyedSearchResults() {
  const location = useLocation();
  return <ResultsPage key={`search:${location.search}`} />;
}

function KeyedTopicResults() {
  const { topicId } = useParams<{ topicId: string }>();
  return <ResultsPage key={`topic:${topicId ?? ''}`} />;
}

function TelegramHashSanitizer() {
  const location = useLocation();
  const navigate = useNavigate();

  useEffect(() => {
    const raw = `${location.pathname}${location.search}${window.location.hash}`;
    const sanitized = sanitizeTelegramLocation(raw);
    if (sanitized !== null && sanitized !== `${location.pathname}${location.search}`) {
      navigate(sanitized, { replace: true });
    }
  }, [location.pathname, location.search, navigate]);

  return null;
}

function SpeedInsightsTracker() {
  const { pathname } = useLocation();
  let route = pathname || '/';
  if (matchPath('/article/:id', pathname)) {
    route = '/article/[id]';
  } else if (matchPath('/topics/:topicId/entries', pathname)) {
    route = '/topics/[topicId]/entries';
  }
  return <SpeedInsights route={route} />;
}

const AUTH_CALLBACK_PATHS = new Set([
  '/auth/callback',
  '/auth/callback/',
  '/auth/telegram/callback',
  '/auth/telegram/callback/',
  '/auth/google/callback',
  '/auth/google/callback/',
  '/auth/linkedin/callback',
  '/auth/linkedin/callback/',
]);

function AppRoutes() {
  const location = useLocation();
  if (AUTH_CALLBACK_PATHS.has(location.pathname)) {
    return (
      <Suspense fallback={<RouteLoadingFallback />}>
        <AuthCallbackPage />
      </Suspense>
    );
  }

  return (
    <AppShell>
      <Suspense fallback={<RouteLoadingFallback />}>
        <Routes>
          <Route path="/" element={<HomePage />} />
          <Route path="/more" element={<MorePage />} />
          <Route path="/about" element={<AboutPage />} />
          <Route path="/what-we-do" element={<WhatWeDoPage />} />
          <Route path="/terms" element={<TermPage />} />
          <Route path="/privacy" element={<PrivacyPage />} />
          <Route path="/search" element={<KeyedSearchResults />} />
          <Route
            path="/topics/:topicId/entries"
            element={<KeyedTopicResults />}
          />
          <Route path="/article/:id" element={<ArticleDetailPage />} />
          <Route path="/telegram-support" element={<TelegramSupportPage />} />
          <Route path="/markets" element={<MarketsPage />} />
          <Route path="/agent" element={<AgentPage />} />
          <Route path="/for-fun" element={<ForFunPage />} />
          <Route path="/meeting" element={<MeetingPage />} />
          <Route path="/memory" element={<MemoryPage />} />
          <Route path="/settings" element={<SettingPage />} />
          <Route path="*" element={<NotFoundPage />} />
        </Routes>
      </Suspense>
    </AppShell>
  );
}

export function App() {
  const isAuthCallback =
    typeof window !== 'undefined' &&
    AUTH_CALLBACK_PATHS.has(window.location.pathname);

  return (
    <BrowserRouter>
      <AppProvider>
        <TelegramHashSanitizer />
        <SeoManager />
        <AnalyticsTracker />
        {import.meta.env.PROD && <SpeedInsightsTracker />}
        {!isAuthCallback && <SplashScreen />}
        <AppRoutes />
      </AppProvider>
    </BrowserRouter>
  );
}

export default App;
