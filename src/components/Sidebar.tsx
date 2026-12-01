import { useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  BrainCircuit,
  CheckCircle2,
  Lock,
  LogIn,
  LogOut,
  Mail,
  Send,
  Sparkles,
  SquarePen,
  Tag,
  Trash2,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { getTopicLabel, type TopicItem } from '../types/models';
import { ThemeMenuTile } from './ThemeMenu';

export function AppSidebar({
  currentPath,
  onNavigate,
}: {
  currentPath: string;
  onNavigate?: () => void;
}) {
  const navigate = useNavigate();
  const {
    user,
    logout,
    openAuthDialog,
    openContactDialog,
    topics,
    topicsLoadingMore,
    topicsError,
    topicsHasMore,
    loadTopics,
    loadMoreTopics,
    deleteTopic,
    isInTelegram,
    activeTopicId,
    setActiveTopicId,
    showToast,
    t,
  } = useApp();

  const [profileOpen, setProfileOpen] = useState(false);
  const [topicToDelete, setTopicToDelete] = useState<TopicItem | null>(null);
  const [deleting, setDeleting] = useState(false);
  const profileRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!profileOpen) return;
    const handleOutside = (e: MouseEvent) => {
      if (profileRef.current && !profileRef.current.contains(e.target as Node)) {
        setProfileOpen(false);
      }
    };
    document.addEventListener('mousedown', handleOutside);
    return () => document.removeEventListener('mousedown', handleOutside);
  }, [profileOpen]);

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

  const tileBase =
    'mx-2 my-0.5 flex w-[calc(100%-16px)] items-center gap-3 rounded-xl px-4 text-left text-sm transition-colors cursor-pointer';

  const navItemClass = (selected: boolean, dense = false) =>
    `${tileBase} ${dense ? 'py-2.5' : 'py-3'} ${
      selected
        ? 'bg-[var(--color-ink)]/[0.08] font-semibold text-[var(--color-ink)]'
        : 'text-[var(--color-ink)] hover:bg-[var(--color-ink)]/[0.05]'
    }`;

  return (
    <aside className="flex h-full w-full flex-col bg-[var(--color-sidebar)]">
      <div className="flex h-14 shrink-0 items-center justify-between gap-2 border-b border-[var(--color-line)]/60 px-4">
        <div className="flex min-w-0 items-center gap-2">
          <div className="flex h-7 w-7 shrink-0 items-center justify-center rounded-lg bg-[var(--color-accent)] text-[var(--color-on-accent)]">
            <Sparkles className="h-4 w-4" />
          </div>
          <span className="truncate text-sm font-bold tracking-tight text-[var(--color-ink)]">
            {t('app_name')}
          </span>
        </div>
        <button
          type="button"
          onClick={() => go('/')}
          title={t('new_chat')}
          aria-label={t('new_chat')}
          className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl text-[var(--color-ink)] transition-colors hover:bg-[var(--color-ink)]/[0.06] cursor-pointer"
        >
          <SquarePen className="h-[18px] w-[18px]" />
        </button>
      </div>

      <nav className="flex-1 overflow-y-auto pt-3 pb-3">
        <button
          type="button"
          onClick={() => go('/')}
          className={navItemClass(currentPath === '/')}
        >
          <img
            src="/assets/icons/icon_home.svg"
            alt=""
            className="h-6 w-6 shrink-0 dark:invert"
          />
          <span className="truncate text-[14px] font-medium">{t('home')}</span>
        </button>

        <button
          type="button"
          onClick={() => go('/agent')}
          className={navItemClass(currentPath === '/agent', true)}
        >
          <BrainCircuit className="h-5 w-5 shrink-0 text-[var(--color-ink)]" />
          <span className="truncate">{t('agent')}</span>
        </button>

        {user !== null && (
          <div className="mt-1">
            <div className="flex items-center gap-3 px-6 py-2.5 text-[14px] font-medium text-[var(--color-ink)]">
              <img
                src="/assets/icons/icon_recent.svg"
                alt=""
                className="h-6 w-6 shrink-0 dark:invert"
              />
              <span>{t('recent')}</span>
            </div>

            {topicsError && topics.length === 0 && (
              <div className="flex items-center justify-between gap-2 px-6 py-2">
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
                  className={`mx-2 my-0.5 flex items-center rounded-xl transition-colors ${
                    isSelected
                      ? 'bg-[var(--color-ink)]/[0.08] font-semibold'
                      : 'hover:bg-[var(--color-ink)]/[0.05]'
                  }`}
                >
                  <button
                    type="button"
                    onClick={() => {
                      if (topic.id !== undefined) {
                        go(
                          `/topics/${topic.id}/entries?label=${encodeURIComponent(label)}`,
                          false,
                        );
                      } else {
                        go(`/search?q=${encodeURIComponent(label)}`, false);
                      }
                    }}
                    className="flex min-w-0 flex-1 items-center gap-3 px-4 py-2 text-left text-sm text-[var(--color-ink)] cursor-pointer"
                  >
                    <Tag className="h-[18px] w-[18px] shrink-0 text-[var(--color-muted)]" />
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
                      className="mr-2 flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 cursor-pointer"
                    >
                      <Trash2 className="h-[17px] w-[17px]" />
                    </button>
                  )}
                </div>
              );
            })}

            {topicsLoadingMore && (
              <div className="px-6 py-2">
                <div className="h-4 w-4 animate-spin rounded-full border-2 border-[var(--color-line)] border-t-[var(--color-accent)]" />
              </div>
            )}

            {topicsHasMore && !topicsLoadingMore && topics.length > 0 && (
              <button
                type="button"
                onClick={loadMoreTopics}
                className="w-full px-6 py-2 text-left text-[13px] text-[var(--color-muted)] hover:bg-[var(--color-ink)]/[0.05] hover:text-[var(--color-ink)] cursor-pointer"
              >
                {t('load_more_topics')}
              </button>
            )}
          </div>
        )}

        <button
          type="button"
          onClick={() => go('/about')}
          className={navItemClass(currentPath === '/about', true)}
        >
          <img
            src="/assets/icons/icon_about_us.svg"
            alt=""
            className="h-6 w-6 shrink-0 dark:invert"
          />
          <span className="truncate">{t('about_us')}</span>
        </button>

        <button
          type="button"
          onClick={() => go('/what-we-do')}
          className={navItemClass(currentPath === '/what-we-do', true)}
        >
          <img
            src="/assets/icons/icon_what_we_do.svg"
            alt=""
            className="h-6 w-6 shrink-0 dark:invert"
          />
          <span className="truncate">{t('what_we_do')}</span>
        </button>

        <button
          type="button"
          onClick={() => go('/terms')}
          className={navItemClass(currentPath === '/terms', true)}
        >
          <img
            src="/assets/icons/icon_term.svg"
            alt=""
            className="h-6 w-6 shrink-0 dark:invert"
          />
          <span className="truncate">{t('terms_conditions')}</span>
        </button>

        <button
          type="button"
          onClick={() => go('/privacy')}
          className={navItemClass(currentPath === '/privacy', true)}
        >
          <img
            src="/assets/icons/icon_privacy.svg"
            alt=""
            className="h-6 w-6 shrink-0 dark:invert"
          />
          <span className="truncate">{t('privacy_policy')}</span>
        </button>

        <button
          type="button"
          onClick={() => {
            onNavigate?.();
            openContactDialog();
          }}
          className={navItemClass(false, true)}
        >
          <Mail className="h-5 w-5 shrink-0 text-[var(--color-ink)]" />
          <span className="truncate">{t('contact_us')}</span>
        </button>

        {isInTelegram && (
          <button
            type="button"
            onClick={() => go('/telegram-support')}
            className={navItemClass(currentPath === '/telegram-support', true)}
          >
            <Send className="h-5 w-5 shrink-0 text-[#0088CC]" />
            <span className="truncate">{t('telegram_mini_app')}</span>
          </button>
        )}
      </nav>

      {/* Bottom section: divider, theme switcher, profile, version */}
      <div className="border-t border-[var(--color-line)]">
        <ThemeMenuTile />

        <div ref={profileRef} className="relative p-5">
          {user === null ? (
            <button
              type="button"
              onClick={() => openAuthDialog('signIn')}
              className="flex w-full items-center gap-3 rounded-xl p-2 text-left transition-colors hover:bg-[var(--color-ink)]/[0.05] cursor-pointer"
            >
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-[var(--color-avatar)] text-white">
                <LogIn className="h-5 w-5" />
              </div>
              <span className="truncate text-sm font-semibold text-[var(--color-ink)]">
                {t('sign_in')}
              </span>
            </button>
          ) : (
            <>
              <button
                type="button"
                onClick={() => setProfileOpen((v) => !v)}
                className="flex w-full items-center gap-3 rounded-xl p-2 text-left transition-colors hover:bg-[var(--color-ink)]/[0.05] cursor-pointer"
              >
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-[var(--color-avatar)] text-xl font-medium text-white">
                  {(user.name.trim()[0] ?? 'U').toUpperCase()}
                </div>
                <span className="truncate text-sm font-semibold text-[var(--color-ink)]">
                  {user.name}
                </span>
              </button>

              {profileOpen && (
                <div className="absolute bottom-full left-3 right-3 z-50 mb-1 overflow-hidden rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] shadow-xl">
                  <div className="p-4">
                    <div className="flex items-center gap-3">
                      <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-[var(--color-avatar)] text-lg font-semibold text-white">
                        {(user.name.trim()[0] ?? 'U').toUpperCase()}
                      </div>
                      <div className="min-w-0 flex-1">
                        <div className="truncate text-sm font-semibold text-[var(--color-ink)]">
                          {user.name}
                        </div>
                        {user.email && (
                          <div className="truncate text-xs text-[var(--color-muted)]">
                            {user.email}
                          </div>
                        )}
                      </div>
                    </div>

                    <div className="mt-3 flex items-center gap-1.5 text-xs text-[var(--color-muted)]">
                      <Lock className="h-3.5 w-3.5 shrink-0" />
                      <span className="truncate">
                        {t('signed_in_via', { provider: user.provider })}
                      </span>
                    </div>

                    {user.isVerified && (
                      <div className="mt-1.5 flex items-center gap-1.5 text-xs font-medium text-[var(--color-badge)]">
                        <CheckCircle2 className="h-3.5 w-3.5 shrink-0" />
                        <span>{t('verified_account')}</span>
                      </div>
                    )}
                  </div>

                  <div className="border-t border-[var(--color-line)] py-1.5">
                    <button
                      type="button"
                      onClick={() => {
                        setProfileOpen(false);
                        logout();
                      }}
                      className="flex w-full items-center gap-3 px-4 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
                    >
                      <LogOut className="h-5 w-5 text-[var(--color-danger)]" />
                      <span>{t('sign_out')}</span>
                    </button>
                  </div>
                </div>
              )}
            </>
          )}
        </div>

        <div className="pb-1.5 text-center text-xs font-bold text-[var(--color-ink)]">
          {t('version')}
        </div>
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
}
