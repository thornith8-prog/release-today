import { useApp } from '../context/AppContext';
import { HtmlContentView } from '../components/HtmlContentView';

const ABOUT_FALLBACK_HTML = `
<h2>About Release Today</h2>
<p>Intelligent news aggregation, summarization, and search powered by AI.</p>
<p>We help you discover, search, and stay on top of the stories that matter,
with smart topic tracking and personalized recommendations.</p>
`;

const WHAT_WE_DO_FALLBACK_HTML = `
<h2>What We Do</h2>
<p>We aggregate news across trusted outlets, analyze trending stories, and provide real-time updates.</p>
<ul>
  <li>Aggregate news from trusted sources.</li>
  <li>Let you follow topics and track ongoing coverage.</li>
  <li>Provide AI-assisted search across your recent queries.</li>
</ul>
`;

const PRIVACY_FALLBACK_HTML = `
<h2>Privacy Policy</h2>
<p>We respect your privacy. This page describes how we handle your data.</p>
<ul>
  <li>We do not sell your personal information.</li>
  <li>Search queries are stored only to improve your experience.</li>
  <li>You can delete your topics and recent searches at any time.</li>
</ul>
`;

const TERMS_FALLBACK_HTML = `
<h2>Terms &amp; Conditions</h2>
<p>By using Release Today, you agree to the following terms and conditions.</p>
<ul>
  <li>Content is provided for informational purposes only.</li>
  <li>We are not responsible for third-party publisher content.</li>
  <li>You may not use the service for unlawful purposes.</li>
</ul>
`;

function DynamicSettingPage({
  slug,
  fallbackHtml,
}: {
  slug: string;
  fallbackHtml: string;
}) {
  const { settingsMap } = useApp();
  const remoteHtml = settingsMap[slug]?.contentHtml;
  const html =
    remoteHtml && remoteHtml.trim().length > 0 ? remoteHtml : fallbackHtml;

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto w-full max-w-[1100px] px-4 pt-4 pb-6 sm:px-6 lg:px-10">
        <HtmlContentView key={html} html={html} />
      </div>
    </div>
  );
}

export function AboutPage() {
  return <DynamicSettingPage slug="about-us" fallbackHtml={ABOUT_FALLBACK_HTML} />;
}

export function WhatWeDoPage() {
  return (
    <DynamicSettingPage
      slug="what-we-do"
      fallbackHtml={WHAT_WE_DO_FALLBACK_HTML}
    />
  );
}

export function PrivacyPage() {
  return (
    <DynamicSettingPage slug="privacy" fallbackHtml={PRIVACY_FALLBACK_HTML} />
  );
}

export function TermPage() {
  return <DynamicSettingPage slug="terms" fallbackHtml={TERMS_FALLBACK_HTML} />;
}
