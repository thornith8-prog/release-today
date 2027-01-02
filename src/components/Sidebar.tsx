import React, { memo, useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ChevronUp, PanelLeftClose, PanelLeftOpen, Trash2, X } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { getTopicLabel, type TopicItem } from '../types/models';
import { BrandLogo } from './BrandLogo';
import { ProfileMenuPopover } from './ProfileMenuPopover';
import {
  AboutCompassIcon,
  AgentOrbitIcon,
  ContactDispatchIcon,
  ForFunVoiceIcon,
  HomeFeedIcon,
  MarketsPulseIcon,
  MeetingWaveIcon,
  NewChatIcon,
  PrivacyShieldIcon,
  RecentClockIcon,
  SignInIcon,
  TermsDocumentIcon,
  TopicThreadIcon,
  WhatWeDoLayersIcon,
} from './SidebarIcons';
import { ThemeMenuTile } from './ThemeMenu';

function spawnSidebarRipple(e: React.MouseEvent<HTMLElement>) {
  if (
    typeof window !== 'undefined' &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches
  ) {
    return;
  }
  const target = e.currentTarget;
  const rect = target.getBoundingClientRect();
  const size = Math.max(rect.width, rect.height) * 2.1;
  const isKeyboard = e.detail === 0;
  const x = isKeyboard ? rect.width / 2 : e.clientX - rect.left;
  const y = isKeyboard ? rect.height / 2 : e.clientY - rect.top;

  const ripple = document.createElement('span');
  ripple.className = 'sidebar-click-ripple';
  ripple.style.width = `${size}px`;
  ripple.style.height = `${size}px`;
  ripple.style.left = `${x}px`;
  ripple.style.top = `${y}px`;
  target.appendChild(ripple);

  const cleanup = () => ripple.remove();
  ripple.addEventListener('animationend', cleanup, { once: true });
  window.setTimeout(cleanup, 520);
}

export const AppSidebar = memo(function AppSidebar({
  currentPath,
  collapsed = false,
  isDrawer = false,
  onToggleSidebar,
  onNavigate,
}: {
  currentPath: string;
  collapsed?: boolean;
  isDrawer?: boolean;
  onToggleSidebar?: () => void;
  onNavigate?: () => void;
}) {
  const navigate = useNavigate();
  const {
    user,
    openAuthDialog,
    openContactDialog,
    openProfileDialog,
    logout,
    topics,
    topicsLoadingMore,
    topicsError,
    topicsHasMore,
    loadTopics,
    loadMoreTopics,
    deleteTopic,
    activeTopicId,
    setActiveTopicId,
    showToast,
    t,
  } = useApp();

  const [topicToDelete, setTopicToDelete] = useState<TopicItem | null>(null);
  const [deleting, setDeleting] = useState(false);
  const [avatarFailed, setAvatarFailed] = useState(false);
  const [profileMenuOpen, setProfileMenuOpen] = useState(false);
  const profileTriggerRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    setAvatarFailed(false);
  }, [user?.avatarUrl]);

  useEffect(() => {
    if (!user) {
      setProfileMenuOpen(false);
    }
  }, [user]);

  useEffect(() => {
    setProfileMenuOpen(false);
  }, [currentPath]);

  const go = (to: string, clearTopic = true) => {
    if (clearTopic) {
      setActiveTopicId(null);
    }
    onNavigate?.();
    navigate(to);
  };

  const confirmDelete = async () => {
    if (!topicToDelete || topicToDelete.id === undefined || deleting) return;
    const target = topicToDelete;
    setDeleting(true);
    const ok = await deleteTopic(target.id!);
    setDeleting(false);
    setTopicToDelete(null);
    const label = getTopicLabel(target);
    if (
      ok &&
      (activeTopicId === target.id || currentPath === `/topics/${target.id}/entries`)
    ) {
      setActiveTopicId(null);
      onNavigate?.();
      navigate('/');
    }
    showToast(
      ok
        ? t('topic_deleted', { topic: label })
        : t('topic_delete_failed'),
    );
  };

  const tileBase = collapsed
    ? 'group relative mx-auto my-0.5 flex h-10 w-10 items-center justify-center overflow-hidden rounded-full text-sm transition-[transform,background-color,color] duration-150 ease-[cubic-bezier(0.2,0,0,1)] active:scale-[0.94] cursor-pointer'
    : 'group relative mx-3 my-0.5 flex w-[calc(100%-24px)] items-center gap-3 overflow-hidden rounded-full px-3 text-left text-sm transition-[transform,background-color,color] duration-150 ease-[cubic-bezier(0.2,0,0,1)] active:scale-[0.97] cursor-pointer';

  const navItemClass = (selected: boolean, dense = false) =>
    `${tileBase} ${collapsed ? '' : dense ? 'py-2.5' : 'py-2.5'} ${
      selected
        ? 'bg-[var(--color-accent)]/[0.13] font-semibold text-[var(--color-badge)]'
        : 'text-[var(--color-ink)]/85 hover:bg-[var(--color-ink)]/[0.06] hover:text-[var(--color-ink)]'
    }`;

  const iconTone = (selected: boolean) =>
    selected
      ? 'sidebar-icon-active h-5 w-5 shrink-0 text-[var(--color-accent)] transition-transform duration-150 group-hover:scale-[1.06]'
      : 'h-5 w-5 shrink-0 text-[var(--color-muted)] transition-all duration-150 group-hover:scale-[1.06] group-hover:text-[var(--color-ink)]';

  const activeIndicator = (selected: boolean) =>
    selected && !collapsed ? (
      <span
        aria-hidden="true"
        className="sidebar-active-indicator absolute left-1 top-1/2 h-4 w-[3px] -translate-y-1/2 rounded-full bg-[var(--color-accent)]"
      />
    ) : null;

  const isHome = currentPath === '/';
  const isMarkets = currentPath === '/markets';
  const isAgent = currentPath === '/agent';
  const isForFun = currentPath === '/for-fun';
  const isMeeting = currentPath === '/meeting';
  const isAbout = currentPath === '/about';
  const isWhatWeDo = currentPath === '/what-we-do';
  const isTerms = currentPath === '/terms';
  const isPrivacy = currentPath === '/privacy';

  return (
    <aside className="flex h-full w-full flex-col bg-[var(--color-sidebar)]">
      {/* Sidebar header: expanded shows logo + brand name on left and New Chat + close icon on right; collapsed shows clickable logo to reopen */}
      <div
        className={`flex h-14 shrink-0 items-center ${
          collapsed ? 'justify-center px-2' : 'justify-between gap-2 px-3.5'
        }`}
      >
        {collapsed && !isDrawer && onToggleSidebar ? (
          <button
            type="button"
            onClick={onToggleSidebar}
            title={`${t('toggle_sidebar')} (Ctrl/Cmd + B)`}
            aria-label={t('toggle_sidebar')}
            aria-expanded={false}
            aria-controls="app-desktop-sidebar"
            className="group relative flex h-10 w-10 shrink-0 items-center justify-center rounded-full transition-colors hover:bg-[var(--color-ink)]/[0.07] active:scale-[0.94] cursor-pointer"
          >
            <BrandLogo className="h-7 w-7 shrink-0 transition-all duration-150 group-hover:scale-90 group-hover:opacity-0" />
            <PanelLeftOpen
              className="absolute h-5 w-5 scale-90 text-[var(--color-ink)] opacity-0 transition-all duration-150 group-hover:scale-100 group-hover:opacity-100"
              strokeWidth={1.85}
            />
          </button>
        ) : (
          <>
            <button
              type="button"
              onClick={() => go('/')}
              className="flex min-w-0 items-center gap-2.5 rounded-lg px-1.5 py-1 text-left transition-colors hover:bg-[var(--color-ink)]/[0.05] cursor-pointer"
            >
              <BrandLogo className="h-7 w-7 shrink-0" />
              <span className="truncate whitespace-nowrap text-sm font-bold tracking-tight text-[var(--color-ink)]">
                {t('app_name')}
              </span>
            </button>

            <div className="flex shrink-0 items-center gap-1">
              <button
                type="button"
                onClick={(e) => {
                  spawnSidebarRipple(e);
                  go('/');
                }}
                title={t('new_chat')}
                aria-label={t('new_chat')}
                className="group relative flex h-9 w-9 shrink-0 items-center justify-center overflow-hidden rounded-full text-[var(--color-muted)] transition-[transform,background-color,color] duration-150 hover:bg-[var(--color-ink)]/[0.06] hover:text-[var(--color-accent)] active:scale-[0.94] cursor-pointer"
              >
                <NewChatIcon className="h-5 w-5 transition-transform duration-150 group-hover:scale-[1.06]" />
              </button>
              {!isDrawer && onToggleSidebar ? (
                <button
                  type="button"
                  onClick={onToggleSidebar}
                  title={`${t('toggle_sidebar')} (Ctrl/Cmd + B)`}
                  aria-label={t('toggle_sidebar')}
                  aria-expanded={true}
                  aria-controls="app-desktop-sidebar"
                  className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[var(--color-muted)] transition-colors hover:bg-[var(--color-ink)]/[0.06] hover:text-[var(--color-ink)] active:scale-[0.94] cursor-pointer"
                >
                  <PanelLeftClose className="h-5 w-5" strokeWidth={1.85} />
                </button>
              ) : (
                isDrawer && (
                  <button
                    type="button"
                    onClick={onNavigate}
                    title={t('close')}
                    aria-label={t('close')}
                    className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[var(--color-muted)] transition-colors hover:bg-[var(--color-ink)]/[0.06] hover:text-[var(--color-ink)] cursor-pointer"
                  >
                    <X className="h-5 w-5" />
                  </button>
                )
              )}
            </div>
          </>
        )}
      </div>

      {/* Collapsed quick New Chat icon right under clickable logo */}
      {collapsed && (
        <div className="flex shrink-0 justify-center pt-1 pb-2">
          <button
            type="button"
            onClick={(e) => {
              spawnSidebarRipple(e);
              go('/');
            }}
            title={t('new_chat')}
            aria-label={t('new_chat')}
            className="group relative flex h-10 w-10 items-center justify-center overflow-hidden rounded-full bg-[var(--color-ink)]/[0.06] text-[var(--color-ink)]/85 transition-[transform,background-color,color] duration-150 hover:bg-[var(--color-accent)]/[0.14] hover:text-[var(--color-accent)] active:scale-[0.94] cursor-pointer"
          >
            <NewChatIcon className="h-5 w-5 transition-transform duration-150 group-hover:scale-[1.06]" />
          </button>
        </div>
      )}

      <nav className={`flex-1 overflow-y-auto overflow-x-hidden ${collapsed ? 'pt-1 pb-2' : 'pt-2 pb-3'}`}>
        {/* Primary navigation */}
        <button
          type="button"
          title={collapsed ? t('home') : undefined}
          aria-label={t('home')}
          onClick={(e) => {
            spawnSidebarRipple(e);
            go('/');
          }}
          className={navItemClass(isHome)}
        >
          {activeIndicator(isHome)}
          <HomeFeedIcon active={isHome} className={iconTone(isHome)} />
          {!collapsed && (
            <span className="truncate whitespace-nowrap text-[14px]">{t('home')}</span>
          )}
        </button>

        <button
          type="button"
          data-testid="sidebar-markets-btn"
          title={collapsed ? t('markets') : undefined}
          aria-label={t('markets')}
          onClick={(e) => {
            spawnSidebarRipple(e);
            go('/markets');
          }}
          className={navItemClass(isMarkets, true)}
        >
          {activeIndicator(isMarkets)}
          <MarketsPulseIcon active={isMarkets} className={iconTone(isMarkets)} />
          {!collapsed && (
            <span className="truncate whitespace-nowrap text-[14px]">{t('markets')}</span>
          )}
        </button>

        <button
          type="button"
          title={collapsed ? t('agent') : undefined}
          aria-label={t('agent')}
          onClick={(e) => {
            spawnSidebarRipple(e);
            go('/agent');
          }}
          className={navItemClass(isAgent, true)}
        >
          {activeIndicator(isAgent)}
          <AgentOrbitIcon active={isAgent} className={iconTone(isAgent)} />
          {!collapsed && (
            <span className="truncate whitespace-nowrap text-[14px]">{t('agent')}</span>
          )}
        </button>

        <button
          type="button"
          title={collapsed ? t('for_fun') : undefined}
          aria-label={t('for_fun')}
          onClick={(e) => {
            spawnSidebarRipple(e);
            go('/for-fun');
          }}
          className={navItemClass(isForFun, true)}
        >
          {activeIndicator(isForFun)}
          <ForFunVoiceIcon active={isForFun} className={iconTone(isForFun)} />
          {!collapsed && (
            <span className="truncate whitespace-nowrap text-[14px]">{t('for_fun')}</span>
          )}
        </button>

        {user !== null && (
          <button
            type="button"
            data-testid="sidebar-meeting-btn"
            title={collapsed ? t('meeting') : undefined}
            aria-label={t('meeting')}
            onClick={(e) => {
              spawnSidebarRipple(e);
              go('/meeting');
            }}
            className={navItemClass(isMeeting, true)}
          >
            {activeIndicator(isMeeting)}
            <MeetingWaveIcon active={isMeeting} className={iconTone(isMeeting)} />
            {!collapsed && (
              <span className="truncate whitespace-nowrap text-[14px]">{t('meeting')}</span>
            )}
          </button>
        )}

        {user !== null && !collapsed && (
          <div className="mt-2 pt-2 border-t border-[var(--color-line)]/50">
            <div className="flex items-center gap-2.5 px-5 py-2 text-[12px] font-semibold uppercase tracking-wider text-[var(--color-muted)]">
              <RecentClockIcon className="h-4 w-4 shrink-0 text-[var(--color-muted)]" />
              <span className="whitespace-nowrap">{t('recent')}</span>
            </div>

            {topicsError && topics.length === 0 && (
              <div className="flex items-center justify-between gap-2 px-5 py-2">
                <p className="min-w-0 flex-1 text-xs text-[var(--color-danger)] line-clamp-2">
                  {topicsError}
                </p>
                <button
                  type="button"
                  onClick={() => void loadTopics()}
                  className="shrink-0 text-xs font-semibold text-[var(--color-badge)] hover:underline cursor-pointer"
                >
                  {t('retry')}
                </button>
              </div>
            )}

            {topics.map((topic, idx) => {
              const label = getTopicLabel(topic);
              const topicPath =
                topic.id !== undefined ? `/topics/${topic.id}/entries` : null;
              const isSelected = topicPath !== null && currentPath === topicPath;
              return (
                <div
                  key={`${topic.id ?? label}-${idx}`}
                  className={`group relative mx-2 my-0.5 flex items-center overflow-hidden rounded-xl transition-[transform,background-color,color] duration-150 ease-[cubic-bezier(0.16,1,0.3,1)] active:scale-[0.98] ${
                    isSelected
                      ? 'bg-[var(--color-ink)]/[0.08] font-semibold'
                      : 'hover:bg-[var(--color-ink)]/[0.05]'
                  }`}
                >
                  {activeIndicator(isSelected)}
                  <button
                    type="button"
                    onClick={(e) => {
                      spawnSidebarRipple(e);
                      if (topic.id !== undefined) {
                        go(
                          `/topics/${topic.id}/entries?label=${encodeURIComponent(label)}`,
                          false,
                        );
                      } else {
                        go(`/search?q=${encodeURIComponent(label)}`, false);
                      }
                    }}
                    className="relative flex min-w-0 flex-1 items-center gap-3 overflow-hidden px-3.5 py-2 text-left text-sm text-[var(--color-ink)] cursor-pointer"
                  >
                    <TopicThreadIcon
                      active={isSelected}
                      className={
                        isSelected
                          ? 'sidebar-icon-active h-[18px] w-[18px] shrink-0 text-[var(--color-ink)]'
                          : 'h-[18px] w-[18px] shrink-0 text-[var(--color-muted)] transition-colors group-hover:text-[var(--color-ink)]'
                      }
                    />
                    <div className="min-w-0 flex-1">
                      <div className="truncate">{label}</div>
                      {topic.description && topic.description.trim().length > 0 && (
                        <div className="truncate text-xs text-[var(--color-muted)]">
                          {topic.description}
                        </div>
                      )}
                    </div>
                  </button>
                  {topic.id !== undefined && (
                    <button
                      type="button"
                      title={t('delete_topic')}
                      aria-label={t('delete_topic')}
                      onClick={(e) => {
                        e.stopPropagation();
                        setTopicToDelete(topic);
                      }}
                      className="mr-2 flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-[var(--color-danger)]/80 hover:bg-[var(--color-danger)]/10 hover:text-[var(--color-danger)] cursor-pointer"
                    >
                      <Trash2 className="h-[16px] w-[16px]" strokeWidth={1.75} />
                    </button>
                  )}
                </div>
              );
            })}

            {topicsLoadingMore && (
              <div className="px-5 py-2">
                <div className="h-4 w-4 animate-spin rounded-full border-2 border-[var(--color-line)] border-t-[var(--color-accent)]" />
              </div>
            )}

            {topicsHasMore && !topicsLoadingMore && topics.length > 0 && (
              <button
                type="button"
                onClick={loadMoreTopics}
                className="w-full px-5 py-2 text-left text-[13px] text-[var(--color-muted)] hover:bg-[var(--color-ink)]/[0.05] hover:text-[var(--color-ink)] cursor-pointer"
              >
                {t('load_more_topics')}
              </button>
            )}
          </div>
        )}

        {/* Editorial info & legal links */}
        {!collapsed && (
        <div className="mt-2 pt-2 border-t border-[var(--color-line)]/50">
          <button
            type="button"
            onClick={(e) => {
              spawnSidebarRipple(e);
              go('/about');
            }}
            className={navItemClass(isAbout, true)}
          >
            {activeIndicator(isAbout)}
            <AboutCompassIcon active={isAbout} className={iconTone(isAbout)} />
            <span className="truncate">{t('about_us')}</span>
          </button>

          <button
            type="button"
            onClick={(e) => {
              spawnSidebarRipple(e);
              go('/what-we-do');
            }}
            className={navItemClass(isWhatWeDo, true)}
          >
            {activeIndicator(isWhatWeDo)}
            <WhatWeDoLayersIcon active={isWhatWeDo} className={iconTone(isWhatWeDo)} />
            <span className="truncate">{t('what_we_do')}</span>
          </button>

          <button
            type="button"
            onClick={(e) => {
              spawnSidebarRipple(e);
              go('/terms');
            }}
            className={navItemClass(isTerms, true)}
          >
            {activeIndicator(isTerms)}
            <TermsDocumentIcon active={isTerms} className={iconTone(isTerms)} />
            <span className="truncate">{t('terms_conditions')}</span>
          </button>

          <button
            type="button"
            onClick={(e) => {
              spawnSidebarRipple(e);
              go('/privacy');
            }}
            className={navItemClass(isPrivacy, true)}
          >
            {activeIndicator(isPrivacy)}
            <PrivacyShieldIcon active={isPrivacy} className={iconTone(isPrivacy)} />
            <span className="truncate">{t('privacy_policy')}</span>
          </button>

          <button
            type="button"
            onClick={(e) => {
              spawnSidebarRipple(e);
              onNavigate?.();
              openContactDialog();
            }}
            className={navItemClass(false, true)}
          >
            <ContactDispatchIcon className={iconTone(false)} />
            <span className="truncate">{t('contact_us')}</span>
          </button>
        </div>
        )}

      </nav>

      {/* Bottom section: theme switcher, profile, version */}
      <div className={collapsed ? 'border-t border-[var(--color-line)]/60 py-2 flex flex-col items-center gap-1' : 'border-t border-[var(--color-line)]'}>
        <ThemeMenuTile collapsed={collapsed} />

        <div className={collapsed ? 'relative flex justify-center py-1' : 'relative p-5'}>
          {user === null ? (
            <button
              type="button"
              title={collapsed ? t('sign_in') : undefined}
              aria-label={t('sign_in')}
              onClick={(e) => {
                spawnSidebarRipple(e);
                onNavigate?.();
                openAuthDialog('signIn');
              }}
              className={
                collapsed
                  ? 'group relative flex h-10 w-10 items-center justify-center overflow-hidden rounded-full bg-[var(--color-avatar)] text-white transition-transform duration-150 hover:opacity-90 active:scale-[0.94] cursor-pointer'
                  : 'group relative flex w-full items-center gap-3 overflow-hidden rounded-xl p-2 text-left transition-[transform,background-color] duration-150 hover:bg-[var(--color-ink)]/[0.05] active:scale-[0.97] cursor-pointer'
              }
            >
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-[var(--color-avatar)] text-white">
                <SignInIcon className="h-[18px] w-[18px] transition-transform duration-150 group-hover:translate-x-0.5" />
              </div>
              {!collapsed && (
                <span className="truncate whitespace-nowrap text-sm font-semibold text-[var(--color-ink)]">
                  {t('sign_in')}
                </span>
              )}
            </button>
          ) : (
            <>
              <button
                ref={profileTriggerRef}
                type="button"
                data-testid="sidebar-profile-btn"
                aria-haspopup="menu"
                aria-expanded={profileMenuOpen}
                onClick={(e) => {
                  spawnSidebarRipple(e);
                  setProfileMenuOpen((v) => !v);
                }}
                title={t('profile_menu_label')}
                aria-label={t('profile_menu_label')}
                className={
                  collapsed
                    ? `group relative flex h-10 w-10 items-center justify-center overflow-hidden rounded-full transition-[transform,ring] duration-150 active:scale-[0.94] cursor-pointer ${
                        profileMenuOpen
                          ? 'ring-2 ring-[var(--color-accent)]'
                          : 'hover:ring-2 hover:ring-[var(--color-line)]'
                      }`
                    : `group relative flex w-full items-center gap-3 overflow-hidden rounded-xl p-2 text-left transition-[transform,background-color] duration-150 active:scale-[0.97] cursor-pointer ${
                        profileMenuOpen
                          ? 'bg-[var(--color-ink)]/[0.08]'
                          : 'hover:bg-[var(--color-ink)]/[0.05]'
                      }`
                }
              >
                <div className="flex h-9 w-9 shrink-0 items-center justify-center overflow-hidden rounded-full bg-[var(--color-avatar)] text-lg font-medium text-white">
                  {user.avatarUrl && !avatarFailed ? (
                    <img
                      src={user.avatarUrl}
                      alt={user.name}
                      referrerPolicy="no-referrer"
                      onError={() => setAvatarFailed(true)}
                      className="h-full w-full object-cover"
                    />
                  ) : (
                    <span>{(user.name.trim()[0] ?? 'U').toUpperCase()}</span>
                  )}
                </div>
                {!collapsed && (
                  <>
                    <div className="min-w-0 flex-1">
                      <div className="truncate whitespace-nowrap text-sm font-semibold text-[var(--color-ink)]">
                        {user.name}
                      </div>
                      {user.email && (
                        <div className="truncate whitespace-nowrap text-xs text-[var(--color-muted)]">
                          {user.email}
                        </div>
                      )}
                    </div>
                    <ChevronUp
                      className={`h-4 w-4 shrink-0 text-[var(--color-muted)] transition-transform duration-150 group-hover:text-[var(--color-ink)] ${
                        profileMenuOpen ? 'rotate-180 text-[var(--color-ink)]' : ''
                      }`}
                    />
                  </>
                )}
              </button>

              <ProfileMenuPopover
                open={profileMenuOpen}
                anchorRef={profileTriggerRef}
                currentPath={currentPath}
                onClose={() => setProfileMenuOpen(false)}
                onSelectUserProfile={() => {
                  setProfileMenuOpen(false);
                  onNavigate?.();
                  openProfileDialog();
                }}
                onSelectMemory={() => {
                  setProfileMenuOpen(false);
                  go('/memory');
                }}
                onSelectSetting={() => {
                  setProfileMenuOpen(false);
                  go('/settings');
                }}
                onSelectTelegramMiniApp={() => {
                  setProfileMenuOpen(false);
                  go('/telegram-support');
                }}
                onSignOut={() => {
                  setProfileMenuOpen(false);
                  onNavigate?.();
                  logout();
                }}
              />
            </>
          )}
        </div>

        {!collapsed && (
          <div className="pb-1.5 text-center text-xs font-bold text-[var(--color-ink)]">
            {t('version')}
          </div>
        )}
      </div>

      {/* Delete Topic Confirmation Modal */}
      {topicToDelete && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4">
          <div
            role="dialog"
            aria-modal="true"
            className="w-full max-w-sm rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] p-6 shadow-2xl"
          >
            <h3 className="text-lg font-semibold text-[var(--color-ink)]">
              {t('confirm_delete_topic')}
            </h3>
            <p className="mt-2 text-sm text-[var(--color-muted)]">
              {t('are_you_sure_topic', { topic: getTopicLabel(topicToDelete) })}
            </p>
            <div className="mt-5 flex justify-end gap-2">
              <button
                type="button"
                disabled={deleting}
                onClick={() => setTopicToDelete(null)}
                className="rounded-lg px-4 py-2 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                {t('cancel')}
              </button>
              <button
                type="button"
                disabled={deleting}
                onClick={confirmDelete}
                className="rounded-lg px-4 py-2 text-sm font-semibold text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 cursor-pointer disabled:opacity-50"
              >
                {t('delete')}
              </button>
            </div>
          </div>
        </div>
      )}
    </aside>
  );
});
