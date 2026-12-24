import React, { Suspense, lazy, useEffect, useState } from 'react';
import { AlertCircle, CheckCircle2, RefreshCw, Wifi, WifiOff } from 'lucide-react';
import { useLocation } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { PromptSearchBar } from './PromptSearchBar';
import { ChristmasSnowOverlay } from './ChristmasDecor';
import { AppSidebar } from './Sidebar';
import { TopBar } from './TopBar';

const AuthDialog = lazy(() =>
  import('./AuthDialog').then((m) => ({ default: m.AuthDialog })),
);
const ContactUsDialog = lazy(() =>
  import('./ContactUsDialog').then((m) => ({ default: m.ContactUsDialog })),
);
const ForcePasswordChangeDialog = lazy(() =>
  import('./ForcePasswordChangeDialog').then((m) => ({
    default: m.ForcePasswordChangeDialog,
  })),
);
const ProfileDialog = lazy(() =>
  import('./ProfileDialog').then((m) => ({ default: m.ProfileDialog })),
);

export function AppShell({ children }: { children: React.ReactNode }) {
  const location = useLocation();
  const {
    sidebarOpen,
    toggleSidebar,
    mobileDrawerOpen,
    setMobileDrawerOpen,
    toasts,
    isOnline,
    justReconnected,
    retryConnection,
    authDialogOpen,
    contactDialogOpen,
    profileDialogOpen,
    mustChangePassword,
    user,
    christmasTheme,
    t,
  } = useApp();

  const [isWide, setIsWide] = useState<boolean>(() =>
    typeof window !== 'undefined' ? window.innerWidth >= 1024 : true,
  );
  const [drawerMounted, setDrawerMounted] = useState<boolean>(mobileDrawerOpen);
  const [drawerVisible, setDrawerVisible] = useState<boolean>(mobileDrawerOpen);

  useEffect(() => {
    const mq = window.matchMedia('(min-width: 1024px)');
    const onChange = (e: MediaQueryListEvent) => setIsWide(e.matches);
    setIsWide(mq.matches);
    mq.addEventListener('change', onChange);
    return () => mq.removeEventListener('change', onChange);
  }, []);

  // Automatically close mobile drawer when resizing up to desktop
  useEffect(() => {
    if (isWide && mobileDrawerOpen) {
      setMobileDrawerOpen(false);
    }
  }, [isWide, mobileDrawerOpen, setMobileDrawerOpen]);

  // Smooth enter & exit lifecycle for mobile slide-over drawer
  useEffect(() => {
    if (isWide) {
      setDrawerMounted(false);
      setDrawerVisible(false);
      return;
    }
    if (mobileDrawerOpen) {
      setDrawerMounted(true);
      const raf = window.requestAnimationFrame(() => {
        setDrawerVisible(true);
      });
      return () => window.cancelAnimationFrame(raf);
    }
    setDrawerVisible(false);
    const timer = window.setTimeout(() => {
      setDrawerMounted(false);
    }, 240);
    return () => window.clearTimeout(timer);
  }, [isWide, mobileDrawerOpen]);

  // Keyboard shortcuts matching Gemini / Flutter parity (Ctrl/Cmd+B toggle, Esc close drawer)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'b' && !e.shiftKey && !e.altKey) {
        e.preventDefault();
        if (isWide) {
          toggleSidebar();
        } else {
          setMobileDrawerOpen(!mobileDrawerOpen);
        }
      } else if (e.key === 'Escape' && !isWide && mobileDrawerOpen) {
        setMobileDrawerOpen(false);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [isWide, mobileDrawerOpen, setMobileDrawerOpen, toggleSidebar]);

  const handleMenu = () => {
    if (isWide) {
      toggleSidebar();
    } else {
      setMobileDrawerOpen(!mobileDrawerOpen);
    }
  };

  return (
    <div className="relative flex h-full w-full overflow-hidden bg-[var(--color-surface)] text-[var(--color-ink)]">
      {christmasTheme && <ChristmasSnowOverlay />}
      {/* Desktop Gemini-style collapsible sidebar (280px expanded <-> 68px icon rail) */}
      {isWide && (
        <div
          id="app-desktop-sidebar"
          className="h-full shrink-0 overflow-hidden border-r border-[var(--color-line)] bg-[var(--color-sidebar)] transition-[width] duration-[280ms] ease-[cubic-bezier(0.2,0,0,1)] will-change-[width]"
          style={{ width: sidebarOpen ? 280 : 68 }}
        >
          <div className={`h-full ${sidebarOpen ? 'w-[280px]' : 'w-[68px]'}`}>
            <AppSidebar
              currentPath={location.pathname}
              collapsed={!sidebarOpen}
              onToggleSidebar={toggleSidebar}
            />
          </div>
        </div>
      )}

      {/* Mobile / tablet slide-over drawer with smooth enter & exit */}
      {!isWide && drawerMounted && (
        <div
          className={`fixed inset-0 z-40 flex ${drawerVisible ? 'pointer-events-auto' : 'pointer-events-none'}`}
          aria-hidden={!drawerVisible}
        >
          <div
            className={`fixed inset-0 bg-black/45 transition-opacity duration-[220ms] ease-[cubic-bezier(0.2,0,0,1)] ${
              drawerVisible ? 'opacity-100' : 'opacity-0'
            }`}
            onClick={() => setMobileDrawerOpen(false)}
          />
          <div
            className={`relative z-10 h-full w-[300px] max-w-[85vw] border-r border-[var(--color-line)] bg-[var(--color-sidebar)] shadow-2xl transition-transform duration-[280ms] ease-[cubic-bezier(0.2,0,0,1)] will-change-transform ${
              drawerVisible ? 'translate-x-0' : '-translate-x-full'
            }`}
          >
            <AppSidebar
              currentPath={location.pathname}
              isDrawer
              onNavigate={() => setMobileDrawerOpen(false)}
            />
          </div>
        </div>
      )}

      {/* Main area */}
      <div className="ai-canvas-backdrop flex min-w-0 flex-1 flex-col h-full">
        <TopBar wide={isWide} onMenu={handleMenu} />
        {(!isOnline || justReconnected) && (
          <div
            role="status"
            aria-live="polite"
            className={`flex shrink-0 items-center justify-between gap-3 border-b px-3 py-2 text-xs sm:px-5 sm:text-[13px] ${
              !isOnline
                ? 'border-amber-500/30 bg-amber-500/10 text-amber-800 dark:text-amber-200'
                : 'border-emerald-500/30 bg-emerald-500/10 text-emerald-800 dark:text-emerald-200'
            }`}
          >
            <div className="flex min-w-0 items-center gap-2">
              {!isOnline ? (
                <WifiOff className="h-4 w-4 shrink-0" />
              ) : (
                <Wifi className="h-4 w-4 shrink-0" />
              )}
              <span className="truncate font-medium">
                {!isOnline ? t('offline_banner') : t('reconnected_banner')}
              </span>
            </div>
            {!isOnline && (
              <button
                type="button"
                onClick={retryConnection}
                className="inline-flex shrink-0 items-center gap-1.5 rounded-lg border border-current/25 px-2.5 py-1 text-xs font-semibold hover:bg-current/10 transition-colors cursor-pointer"
              >
                <RefreshCw className="h-3.5 w-3.5" />
                <span>{t('check_connection')}</span>
              </button>
            )}
          </div>
        )}
        <main className="min-h-0 flex-1 overflow-hidden">
          <div
            key={
              location.pathname === '/search'
                ? `${location.pathname}${location.search}`
                : location.pathname
            }
            className="page-enter h-full w-full"
          >
            {children}
          </div>
        </main>
        {location.pathname !== '/agent' &&
          location.pathname !== '/for-fun' &&
          location.pathname !== '/meeting' &&
          location.pathname !== '/memory' &&
          location.pathname !== '/settings' && <PromptSearchBar />}
      </div>

      {/* Global dialogs (code-split and mounted on demand) */}
      <Suspense fallback={null}>
        {authDialogOpen && <AuthDialog />}
        {contactDialogOpen && <ContactUsDialog />}
        {profileDialogOpen && <ProfileDialog />}
        {mustChangePassword && user !== null && <ForcePasswordChangeDialog />}
      </Suspense>

      {/* Floating toast container */}
      {toasts.length > 0 && (
        <div
          role="status"
          aria-live="polite"
          className={`pointer-events-none fixed left-1/2 z-50 flex -translate-x-1/2 flex-col gap-2 ${
            location.pathname === '/agent' ||
            location.pathname === '/for-fun' ||
            location.pathname === '/meeting' ||
            location.pathname === '/memory' ||
            location.pathname === '/settings'
              ? 'bottom-6'
              : 'bottom-24'
          }`}
        >
          {toasts.map((toast) => (
            <div
              key={toast.id}
              className="flex items-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-ink)] px-4 py-2.5 text-sm font-medium text-[var(--color-surface)] shadow-lg"
            >
              {toast.type === 'success' && (
                <CheckCircle2 className="h-4 w-4 shrink-0 text-emerald-400" />
              )}
              {toast.type === 'error' && (
                <AlertCircle className="h-4 w-4 shrink-0 text-rose-400" />
              )}
              <span>{toast.message}</span>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
