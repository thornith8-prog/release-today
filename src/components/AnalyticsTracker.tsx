import { useEffect, useRef } from 'react';
import { useLocation } from 'react-router-dom';
import { initAnalytics, trackPageView } from '../core/analytics';

export function AnalyticsTracker() {
  const location = useLocation();
  const lastTrackedPathRef = useRef<string | null>(null);

  useEffect(() => {
    initAnalytics();
  }, []);

  useEffect(() => {
    const pagePath = `${location.pathname}${location.search}`;
    if (lastTrackedPathRef.current === pagePath) return;

    // Defer one animation frame so SeoManager updates document.title first
    const rafId = window.requestAnimationFrame(() => {
      if (lastTrackedPathRef.current === pagePath) return;
      lastTrackedPathRef.current = pagePath;
      trackPageView(pagePath, document.title);
    });

    return () => {
      window.cancelAnimationFrame(rafId);
    };
  }, [location.pathname, location.search]);

  return null;
}
