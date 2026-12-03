import React, { useEffect, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { AuthDialog } from './AuthDialog';
import { ContactUsDialog } from './ContactUsDialog';
import { ProfileDialog } from './ProfileDialog';
import { PromptSearchBar } from './PromptSearchBar';
import { AppSidebar } from './Sidebar';
import { TopBar } from './TopBar';

export function AppShell({ children }: { children: React.ReactNode }) {
  const location = useLocation();
  const {
    sidebarOpen,
    toggleSidebar,
    mobileDrawerOpen,
    setMobileDrawerOpen,
    toasts,
  } = useApp();

  const [isWide, setIsWide] = useState<boolean>(() =>
    typeof window !== 'undefined' ? window.innerWidth >= 1024 : true,
  );

  useEffect(() => {
    const mq = window.matchMedia('(min-width: 1024px)');
    const onChange = (e: MediaQueryListEvent) => setIsWide(e.matches);
    setIsWide(mq.matches);
    mq.addEventListener('change', onChange);
    return () => mq.removeEventListener('change', onChange);
  }, []);

  const handleMenu = () => {
    if (isWide) {
      toggleSidebar();
    } else {
      setMobileDrawerOpen(true);
    }
  };

  return (
    <div className="flex h-full w-full overflow-hidden bg-[var(--color-surface)] text-[var(--color-ink)]">
      {/* Desktop collapsible sidebar */}
      {isWide && (
        <div
          className="h-full shrink-0 overflow-hidden transition-[width] duration-300 ease-[cubic-bezier(0.2,0,0,1)]"
          style={{ width: sidebarOpen ? 280 : 0 }}
        >
          <div
            className={`h-full w-[280px] border-r border-[var(--color-line)] transition-opacity duration-300 ${
              sidebarOpen ? 'opacity-100 pointer-events-auto' : 'opacity-0 pointer-events-none'
            }`}
          >
            <AppSidebar currentPath={location.pathname} />
          </div>
        </div>
      )}

      {/* Mobile / tablet slide-over drawer */}
      {!isWide && mobileDrawerOpen && (
        <div className="fixed inset-0 z-40 flex">
          <div
            className="fixed inset-0 bg-black/40 transition-opacity"
            onClick={() => setMobileDrawerOpen(false)}
          />
          <div className="relative z-10 h-full w-[300px] max-w-[85vw] border-r border-[var(--color-line)] bg-[var(--color-sidebar)] shadow-2xl">
            <AppSidebar
              currentPath={location.pathname}
              onNavigate={() => setMobileDrawerOpen(false)}
            />
          </div>
        </div>
      )}

      {/* Main area */}
      <div className="flex min-w-0 flex-1 flex-col h-full">
        <TopBar wide={isWide} onMenu={handleMenu} />
        <main className="min-h-0 flex-1 overflow-hidden">{children}</main>
        <PromptSearchBar />
      </div>

      {/* Global dialogs */}
      <AuthDialog />
      <ContactUsDialog />
      <ProfileDialog />

      {/* Floating toast container */}
      {toasts.length > 0 && (
        <div className="pointer-events-none fixed bottom-24 left-1/2 z-50 flex -translate-x-1/2 flex-col gap-2">
          {toasts.map((toast) => (
            <div
              key={toast.id}
              className="rounded-xl bg-[var(--color-ink)] px-4 py-2.5 text-sm font-medium text-[var(--color-surface)] shadow-lg"
            >
              {toast.message}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
