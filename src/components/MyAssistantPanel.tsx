import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  Check,
  CheckCircle2,
  Clock,
  ExternalLink,
  Loader2,
  LogOut,
  Moon,
  Play,
  RefreshCw,
  Save,
  Sun,
  Sunrise,
  Sunset,
  Trash2,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { ApiException, BotRepository, UserPromptsRepository } from '../services/repositories';
import {
  TIME_OF_DAY_SLOTS,
  type BotStatusData,
  type TimeOfDay,
  type UserPromptItem,
  type UserPromptSlotUpsertPayload,
  createEmptyPromptSlots,
} from '../types/models';
import { isBotServiceComingSoonStatus } from '../utils/botStatusUtils';
import { AiAssistantIcon } from './AiAssistantIcon';
import { ChatErrorBanner } from './ChatWidgets';

const MAX_PROMPT_CHARS = 2000;

interface SlotDraft {
  prompt: string;
  isActive: boolean;
}

type DraftMap = Record<TimeOfDay, SlotDraft>;

interface SlotMeta {
  slot: TimeOfDay;
  labelKey: string;
  hoursKey: string;
  templateKeys: readonly [string, string];
  icon: React.ComponentType<{ className?: string }>;
}

const SLOT_CONFIG: readonly SlotMeta[] = [
  {
    slot: 'morning',
    labelKey: 'assistant_slot_morning',
    hoursKey: 'assistant_slot_morning_hours',
    templateKeys: ['assistant_tpl_morning_1', 'assistant_tpl_morning_2'],
    icon: Sunrise,
  },
  {
    slot: 'afternoon',
    labelKey: 'assistant_slot_afternoon',
    hoursKey: 'assistant_slot_afternoon_hours',
    templateKeys: ['assistant_tpl_afternoon_1', 'assistant_tpl_afternoon_2'],
    icon: Sun,
  },
  {
    slot: 'evening',
    labelKey: 'assistant_slot_evening',
    hoursKey: 'assistant_slot_evening_hours',
    templateKeys: ['assistant_tpl_evening_1', 'assistant_tpl_evening_2'],
    icon: Sunset,
  },
  {
    slot: 'night',
    labelKey: 'assistant_slot_night',
    hoursKey: 'assistant_slot_night_hours',
    templateKeys: ['assistant_tpl_night_1', 'assistant_tpl_night_2'],
    icon: Moon,
  },
] as const;

const ALLOWED_TELEGRAM_HOSTS = new Set([
  't.me',
  'telegram.me',
  'telegram.dog',
  'bot.releasetoday.online',
]);

function TelegramIcon({ className = 'h-4 w-4' }: { className?: string }) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="currentColor"
      aria-hidden="true"
      className={className}
    >
      <path d="M21.426 3.574a1.25 1.25 0 0 0-1.31-.21L2.69 10.42a1.2 1.2 0 0 0 .068 2.248l4.388 1.503 1.662 5.217a.9.9 0 0 0 1.524.337l2.43-2.548 4.462 3.29a1.25 1.25 0 0 0 1.964-.733l2.634-14.95a1.25 1.25 0 0 0-.396-1.21Zm-3.61 3.743-7.79 7.058a.6.6 0 0 0-.184.337l-.34 2.573a.15.15 0 0 1-.292.024l-1.15-3.608a.6.6 0 0 1 .264-.7l9.248-5.94a.18.18 0 0 1 .244.256Z" />
    </svg>
  );
}

function getSafeTelegramRedirectUrl(raw: string): string | null {
  try {
    const parsed = new URL(raw);
    if (parsed.protocol !== 'https:') return null;
    if (!ALLOWED_TELEGRAM_HOSTS.has(parsed.hostname.toLowerCase())) return null;
    return parsed.toString();
  } catch {
    return null;
  }
}

function openExternalLinkSafely(url: string): void {
  const link = document.createElement('a');
  link.href = url;
  link.target = '_blank';
  link.rel = 'noopener noreferrer';
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
}

function detectBrowserTimezone(): string {
  try {
    const tz = Intl.DateTimeFormat().resolvedOptions().timeZone;
    if (typeof tz === 'string' && tz.trim()) return tz.trim();
  } catch {
    // Fallback below.
  }
  return 'Asia/Phnom_Penh';
}

function buildDraftsFromSlots(slots: Record<TimeOfDay, UserPromptItem | null>): DraftMap {
  return {
    morning: {
      prompt: slots.morning?.prompt ?? '',
      isActive: slots.morning?.isActive ?? true,
    },
    afternoon: {
      prompt: slots.afternoon?.prompt ?? '',
      isActive: slots.afternoon?.isActive ?? true,
    },
    evening: {
      prompt: slots.evening?.prompt ?? '',
      isActive: slots.evening?.isActive ?? true,
    },
    night: {
      prompt: slots.night?.prompt ?? '',
      isActive: slots.night?.isActive ?? true,
    },
  };
}

function isSlotDirty(saved: UserPromptItem | null, draft: SlotDraft): boolean {
  const draftTrimmed = draft.prompt.trim();
  if (!saved) {
    return draftTrimmed.length > 0;
  }
  return draftTrimmed !== saved.prompt.trim() || draft.isActive !== saved.isActive;
}

function formatUpdatedTimestamp(iso: string | undefined, locale: string): string | null {
  if (!iso) return null;
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return null;
  try {
    return new Intl.DateTimeFormat(locale === 'km' ? 'km-KH' : 'en-US', {
      month: 'short',
      day: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    }).format(date);
  } catch {
    return date.toLocaleDateString();
  }
}

export interface MyAssistantPanelProps {
  onRunInResearchAgent: (promptText: string) => void;
  onServiceUnavailableChange?: (unavailable: boolean) => void;
}

export function MyAssistantPanel({
  onRunInResearchAgent,
  onServiceUnavailableChange,
}: MyAssistantPanelProps) {
  const { language, showToast, onlineRecoveryCount, t } = useApp();

  const userTimezone = useMemo(() => detectBrowserTimezone(), []);

  // Telegram Bot membership state (GET /v1/status)
  const [botStatus, setBotStatus] = useState<BotStatusData | null>(null);
  const [isCheckingStatus, setIsCheckingStatus] = useState(true);
  const [statusError, setStatusError] = useState<string | null>(null);
  const [isJoining, setIsJoining] = useState(false);
  const [isLeaving, setIsLeaving] = useState(false);
  const [confirmLeave, setConfirmLeave] = useState(false);
  const [pendingJoinUrl, setPendingJoinUrl] = useState<string | null>(null);

  // Prompts state (loaded once joined === true)
  const [savedSlots, setSavedSlots] = useState<Record<TimeOfDay, UserPromptItem | null>>(
    () => createEmptyPromptSlots(),
  );
  const [drafts, setDrafts] = useState<DraftMap>(() =>
    buildDraftsFromSlots(createEmptyPromptSlots()),
  );
  const [currentWindowSlot, setCurrentWindowSlot] = useState<TimeOfDay | null>(null);
  const [resolvedTimezone, setResolvedTimezone] = useState<string>(userTimezone);
  const [isLoadingPrompts, setIsLoadingPrompts] = useState(false);
  const [promptsError, setPromptsError] = useState<string | null>(null);

  const [isRefreshing, setIsRefreshing] = useState(false);
  const [savingSlot, setSavingSlot] = useState<TimeOfDay | null>(null);
  const [isBatchSaving, setIsBatchSaving] = useState(false);
  const [deletingSlot, setDeletingSlot] = useState<TimeOfDay | null>(null);
  const [confirmDeleteSlot, setConfirmDeleteSlot] = useState<TimeOfDay | null>(null);
  const [togglingSlot, setTogglingSlot] = useState<TimeOfDay | null>(null);
  const [slotErrors, setSlotErrors] = useState<Partial<Record<TimeOfDay, string>>>({});

  const statusSeqRef = useRef(0);
  const promptsSeqRef = useRef(0);
  const lastAutoCheckRef = useRef(0);

  const loadPrompts = useCallback(
    async (silent = false) => {
      const seq = ++promptsSeqRef.current;
      if (!silent) {
        setIsLoadingPrompts(true);
      }
      setPromptsError(null);

      try {
        const [listData, currentData] = await Promise.all([
          UserPromptsRepository.list(),
          UserPromptsRepository.getCurrent(userTimezone).catch(() => null),
        ]);
        if (seq !== promptsSeqRef.current) return;

        setSavedSlots(listData.slots);
        setDrafts(buildDraftsFromSlots(listData.slots));
        if (currentData) {
          setCurrentWindowSlot(currentData.timeOfDay);
          setResolvedTimezone(currentData.timezone || userTimezone);
        }
      } catch (err) {
        if (seq !== promptsSeqRef.current) return;
        const msg = err instanceof Error ? err.message.trim() : '';
        setPromptsError(msg || t('assistant_load_error'));
      } finally {
        if (seq === promptsSeqRef.current) {
          setIsLoadingPrompts(false);
        }
      }
    },
    [t, userTimezone],
  );

  const checkBotStatus = useCallback(
    async (mode: 'initial' | 'refresh' | 'auto' | 'manual' = 'initial') => {
      const seq = ++statusSeqRef.current;
      if (mode === 'initial') {
        setIsCheckingStatus(true);
      } else if (mode === 'refresh' || mode === 'manual') {
        setIsRefreshing(true);
      }
      setStatusError(null);

      try {
        const nextStatus = await BotRepository.getStatus();
        if (seq !== statusSeqRef.current) return null;

        onServiceUnavailableChange?.(false);
        setBotStatus((prev) => {
          if (prev && !prev.joined && nextStatus.joined) {
            showToast(t('assistant_bot_toast_joined'));
          }
          return nextStatus;
        });

        if (nextStatus.joined) {
          setPendingJoinUrl(null);
          setConfirmLeave(false);
          void loadPrompts(mode === 'refresh');
        } else if (mode === 'manual') {
          showToast(t('assistant_bot_still_waiting'));
        }
        return nextStatus;
      } catch (err) {
        if (seq !== statusSeqRef.current) return null;
        const statusCode = err instanceof ApiException ? err.statusCode : null;
        if (isBotServiceComingSoonStatus(statusCode)) {
          onServiceUnavailableChange?.(true);
          return null;
        }
        onServiceUnavailableChange?.(false);
        const msg = err instanceof Error ? err.message.trim() : '';
        if (mode === 'initial' || mode === 'refresh' || mode === 'manual') {
          setStatusError(msg || t('assistant_bot_status_error'));
        }
        return null;
      } finally {
        if (seq === statusSeqRef.current) {
          setIsCheckingStatus(false);
          setIsRefreshing(false);
        }
      }
    },
    [loadPrompts, onServiceUnavailableChange, showToast, t],
  );

  useEffect(() => {
    void checkBotStatus('initial');
  }, [checkBotStatus]);

  // Auto re-check status when returning from Telegram after clicking Join
  useEffect(() => {
    if (!pendingJoinUrl || botStatus?.joined) return;

    const triggerCheck = () => {
      const now = Date.now();
      if (now - lastAutoCheckRef.current < 2000) return;
      lastAutoCheckRef.current = now;
      void checkBotStatus('auto');
    };

    const handleVisibility = () => {
      if (document.visibilityState === 'visible') {
        triggerCheck();
      }
    };

    window.addEventListener('focus', triggerCheck);
    document.addEventListener('visibilitychange', handleVisibility);
    return () => {
      window.removeEventListener('focus', triggerCheck);
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, [botStatus?.joined, checkBotStatus, pendingJoinUrl]);

  // Auto-recover after offline reconnect
  const recoveryRef = useRef({ statusError, promptsError, isCheckingStatus, joined: botStatus?.joined });
  recoveryRef.current = {
    statusError,
    promptsError,
    isCheckingStatus,
    joined: botStatus?.joined,
  };

  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    if (recoveryRef.current.statusError && !recoveryRef.current.isCheckingStatus) {
      void checkBotStatus('initial');
    } else if (recoveryRef.current.joined && recoveryRef.current.promptsError) {
      void loadPrompts();
    }
  }, [onlineRecoveryCount, checkBotStatus, loadPrompts]);

  const handleJoinBot = async () => {
    setIsJoining(true);
    setStatusError(null);
    try {
      const joinRes = await BotRepository.join();
      const safeUrl = joinRes.redirectUrl
        ? getSafeTelegramRedirectUrl(joinRes.redirectUrl)
        : null;

      // Immediately verify whether backend refreshed an existing join or created a pending join
      const updatedStatus = await BotRepository.getStatus().catch(() => null);
      if (updatedStatus?.joined) {
        setBotStatus(updatedStatus);
        setPendingJoinUrl(null);
        showToast(t('assistant_bot_toast_joined'));
        void loadPrompts();
        return;
      }

      if (safeUrl) {
        setPendingJoinUrl(safeUrl);
        openExternalLinkSafely(safeUrl);
      } else {
        showToast(t('assistant_bot_status_error'));
      }
    } catch (err) {
      const statusCode = err instanceof ApiException ? err.statusCode : null;
      if (isBotServiceComingSoonStatus(statusCode)) {
        onServiceUnavailableChange?.(true);
        return;
      }
      const msg = err instanceof Error ? err.message.trim() : '';
      showToast(msg || t('assistant_bot_status_error'));
    } finally {
      setIsJoining(false);
    }
  };

  const handleLeaveBot = async () => {
    setIsLeaving(true);
    setConfirmLeave(false);
    try {
      await BotRepository.leave();
      setBotStatus((prev) => ({
        userId: prev?.userId ?? '',
        joined: false,
        memberships: [],
      }));
      setPendingJoinUrl(null);
      setConfirmDeleteSlot(null);
      setSlotErrors({});
      showToast(t('assistant_bot_toast_left'));
    } catch (err) {
      const statusCode = err instanceof ApiException ? err.statusCode : null;
      if (isBotServiceComingSoonStatus(statusCode)) {
        onServiceUnavailableChange?.(true);
        return;
      }
      const msg = err instanceof Error ? err.message.trim() : '';
      showToast(msg || t('assistant_bot_status_error'));
    } finally {
      setIsLeaving(false);
    }
  };

  const isJoined = Boolean(botStatus?.joined);

  const connectedAccountLabel = useMemo(() => {
    const activeMembership =
      botStatus?.memberships.find((m) => m.status === 'joined') ??
      botStatus?.memberships[0];
    if (!activeMembership) return null;
    if (activeMembership.username) return `@${activeMembership.username}`;
    const fullName = [activeMembership.firstName, activeMembership.lastName]
      .filter(Boolean)
      .join(' ')
      .trim();
    return fullName || null;
  }, [botStatus]);

  const activeCount = useMemo(
    () =>
      TIME_OF_DAY_SLOTS.reduce(
        (acc, slot) => acc + (savedSlots[slot]?.isActive ? 1 : 0),
        0,
      ),
    [savedSlots],
  );

  const dirtyUpsertSlots = useMemo(() => {
    return TIME_OF_DAY_SLOTS.filter((slot) => {
      const draft = drafts[slot];
      return isSlotDirty(savedSlots[slot], draft) && draft.prompt.trim().length > 0;
    });
  }, [drafts, savedSlots]);

  const currentWindowLabel = useMemo(() => {
    if (!currentWindowSlot) return null;
    const found = SLOT_CONFIG.find((item) => item.slot === currentWindowSlot);
    return found ? t(found.labelKey) : currentWindowSlot;
  }, [currentWindowSlot, t]);

  const isPromptBusy =
    savingSlot !== null || isBatchSaving || deletingSlot !== null || togglingSlot !== null;
  const isBotBusy = isCheckingStatus || isJoining || isLeaving;

  const updateDraft = (slot: TimeOfDay, patch: Partial<SlotDraft>) => {
    setDrafts((prev) => ({
      ...prev,
      [slot]: { ...prev[slot], ...patch },
    }));
    if (slotErrors[slot]) {
      setSlotErrors((prev) => {
        const next = { ...prev };
        delete next[slot];
        return next;
      });
    }
  };

  const handleSaveSlot = async (slot: TimeOfDay) => {
    const meta = SLOT_CONFIG.find((item) => item.slot === slot);
    const draft = drafts[slot];
    const trimmed = draft.prompt.trim();

    if (!trimmed) {
      setSlotErrors((prev) => ({ ...prev, [slot]: t('assistant_validation_empty') }));
      return;
    }

    setSavingSlot(slot);
    setConfirmDeleteSlot(null);
    setSlotErrors((prev) => {
      const next = { ...prev };
      delete next[slot];
      return next;
    });

    try {
      const saved = await UserPromptsRepository.upsert(slot, {
        prompt: trimmed,
        isActive: draft.isActive,
      });
      setSavedSlots((prev) => ({ ...prev, [slot]: saved }));
      setDrafts((prev) => ({
        ...prev,
        [slot]: { prompt: saved.prompt, isActive: saved.isActive },
      }));
      showToast(
        t('assistant_toast_saved', { slot: meta ? t(meta.labelKey) : slot }),
      );
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      showToast(msg || t('assistant_load_error'));
    } finally {
      setSavingSlot(null);
    }
  };

  const handleBatchSave = async () => {
    if (dirtyUpsertSlots.length === 0) return;

    const payload: UserPromptSlotUpsertPayload[] = dirtyUpsertSlots.map((slot) => ({
      timeOfDay: slot,
      prompt: drafts[slot].prompt.trim(),
      isActive: drafts[slot].isActive,
    }));

    setIsBatchSaving(true);
    setConfirmDeleteSlot(null);
    setSlotErrors({});

    try {
      const listData = await UserPromptsRepository.batchUpsert(payload);
      setSavedSlots(listData.slots);
      setDrafts(buildDraftsFromSlots(listData.slots));
      showToast(t('assistant_toast_saved_all', { count: payload.length }));
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      showToast(msg || t('assistant_load_error'));
    } finally {
      setIsBatchSaving(false);
    }
  };

  const handleToggleSlotActive = async (slot: TimeOfDay) => {
    const existing = savedSlots[slot];
    const draft = drafts[slot];
    const nextActive = !draft.isActive;

    // If this slot already exists and its prompt text is unchanged, persist toggle immediately
    if (existing && draft.prompt.trim() === existing.prompt.trim()) {
      const meta = SLOT_CONFIG.find((item) => item.slot === slot);
      setTogglingSlot(slot);
      try {
        const updated = await UserPromptsRepository.upsert(slot, {
          prompt: existing.prompt,
          isActive: nextActive,
        });
        setSavedSlots((prev) => ({ ...prev, [slot]: updated }));
        setDrafts((prev) => ({
          ...prev,
          [slot]: { prompt: updated.prompt, isActive: updated.isActive },
        }));
        showToast(
          t(nextActive ? 'assistant_toast_toggled_on' : 'assistant_toast_toggled_off', {
            slot: meta ? t(meta.labelKey) : slot,
          }),
        );
      } catch (err) {
        const msg = err instanceof Error ? err.message.trim() : '';
        showToast(msg || t('assistant_load_error'));
      } finally {
        setTogglingSlot(null);
      }
      return;
    }

    updateDraft(slot, { isActive: nextActive });
  };

  const handleDeleteSlot = async (slot: TimeOfDay) => {
    const meta = SLOT_CONFIG.find((item) => item.slot === slot);
    setDeletingSlot(slot);
    setConfirmDeleteSlot(null);

    try {
      await UserPromptsRepository.remove(slot);
      setSavedSlots((prev) => ({ ...prev, [slot]: null }));
      setDrafts((prev) => ({
        ...prev,
        [slot]: { prompt: '', isActive: true },
      }));
      showToast(
        t('assistant_toast_deleted', { slot: meta ? t(meta.labelKey) : slot }),
      );
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      showToast(msg || t('assistant_load_error'));
    } finally {
      setDeletingSlot(null);
    }
  };

  return (
    <div className="mt-4 space-y-5">
      {/* Overview & Telegram Bot Status / Join-Leave Card */}
      <section className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-5 shadow-[0_2px_10px_rgba(15,23,42,0.04)]">
        <div className="flex flex-col gap-4 md:flex-row md:items-start md:justify-between">
          <div className="min-w-0 flex-1">
            <h2 className="inline-flex items-center gap-2.5 text-base sm:text-lg font-semibold tracking-tight text-[var(--color-ink)]">
              <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-xl bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
                <AiAssistantIcon className="h-4.5 w-4.5" />
              </span>
              <span>{t('assistant_title')}</span>
            </h2>
            <p className="mt-1.5 text-sm leading-relaxed text-[var(--color-muted)] break-words">
              {t('assistant_subtitle')}
            </p>

            {/* Quiet inline connection & schedule metadata */}
            <div className="mt-3 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-[var(--color-muted)] tabular-nums">
              {isCheckingStatus ? (
                <span className="inline-flex items-center gap-1.5">
                  <Loader2 className="h-3.5 w-3.5 animate-spin text-[var(--color-accent)]" />
                  <span>{t('assistant_bot_checking')}</span>
                </span>
              ) : isJoined ? (
                <>
                  <span className="inline-flex items-center gap-1 font-medium text-emerald-700 dark:text-emerald-400">
                    <CheckCircle2 className="h-3.5 w-3.5 shrink-0" />
                    <span>
                      {t('assistant_bot_connected')}
                      {connectedAccountLabel ? ` (${connectedAccountLabel})` : ''}
                    </span>
                  </span>
                  <span aria-hidden="true">·</span>
                  <span className="font-medium text-[var(--color-ink)]">
                    {t('assistant_configured_summary', { active: activeCount })}
                  </span>
                  {currentWindowLabel && (
                    <>
                      <span aria-hidden="true">·</span>
                      <span className="inline-flex items-center gap-1">
                        <Clock className="h-3.5 w-3.5 shrink-0 text-[var(--color-badge)]" />
                        <span>
                          {t('assistant_current_slot_label')}:{' '}
                          <strong className="font-semibold text-[var(--color-ink)]">
                            {currentWindowLabel}
                          </strong>
                        </span>
                      </span>
                    </>
                  )}
                  {resolvedTimezone && (
                    <>
                      <span aria-hidden="true">·</span>
                      <span>{resolvedTimezone}</span>
                    </>
                  )}
                </>
              ) : (
                <span>{t('assistant_bot_not_connected')}</span>
              )}
            </div>
          </div>

          {/* Join / Leave Action Controls */}
          {!isCheckingStatus && !statusError && (
            <div className="flex shrink-0 flex-col items-stretch gap-1.5 sm:items-end">
              <div className="flex flex-wrap items-center gap-2">
                {isJoined ? (
                  confirmLeave ? (
                    <>
                      <button
                        type="button"
                        disabled={isBotBusy || isPromptBusy}
                        onClick={() => void handleLeaveBot()}
                        className="inline-flex h-10 items-center justify-center gap-1.5 rounded-xl bg-red-600 px-3.5 text-sm font-semibold text-white whitespace-nowrap transition-opacity hover:opacity-90 disabled:opacity-50 cursor-pointer"
                      >
                        {isLeaving ? (
                          <Loader2 className="h-4 w-4 animate-spin" />
                        ) : (
                          <LogOut className="h-4 w-4 shrink-0" />
                        )}
                        <span>
                          {isLeaving
                            ? t('assistant_bot_leaving')
                            : t('assistant_bot_confirm_leave')}
                        </span>
                      </button>
                      <button
                        type="button"
                        disabled={isBotBusy}
                        onClick={() => setConfirmLeave(false)}
                        className="inline-flex h-10 items-center justify-center rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-3 text-sm font-medium text-[var(--color-ink)] whitespace-nowrap transition-colors hover:bg-[var(--color-field)] cursor-pointer"
                      >
                        {t('assistant_cancel')}
                      </button>
                    </>
                  ) : (
                    <button
                      type="button"
                      disabled={isBotBusy || isPromptBusy}
                      onClick={() => setConfirmLeave(true)}
                      className="inline-flex h-10 flex-1 sm:flex-none items-center justify-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-4 text-sm font-semibold text-red-600 dark:text-red-400 whitespace-nowrap transition-colors hover:bg-red-500/10 disabled:opacity-50 cursor-pointer"
                    >
                      <LogOut className="h-4 w-4 shrink-0" />
                      <span>{t('assistant_bot_leave_btn')}</span>
                    </button>
                  )
                ) : (
                  <button
                    type="button"
                    disabled={isBotBusy}
                    onClick={() => void handleJoinBot()}
                    className="inline-flex h-10 flex-1 sm:flex-none items-center justify-center gap-2 rounded-xl bg-[#229ED9] px-4 text-sm font-semibold text-white whitespace-nowrap transition-opacity hover:opacity-92 disabled:opacity-50 cursor-pointer"
                  >
                    {isJoining ? (
                      <Loader2 className="h-4 w-4 animate-spin shrink-0" />
                    ) : (
                      <TelegramIcon className="h-4 w-4 shrink-0" />
                    )}
                    <span>
                      {isJoining
                        ? t('assistant_bot_joining')
                        : t('assistant_bot_join_btn')}
                    </span>
                  </button>
                )}

                <button
                  type="button"
                  disabled={isBotBusy || isRefreshing || isPromptBusy}
                  onClick={() => void checkBotStatus('refresh')}
                  aria-label={t('assistant_refresh')}
                  title={t('assistant_refresh')}
                  className="inline-flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] disabled:opacity-50 cursor-pointer"
                >
                  <RefreshCw
                    className={`h-4 w-4 ${isRefreshing ? 'animate-spin' : ''}`}
                  />
                </button>
              </div>
              {!isJoined && (
                <p className="text-xs text-[var(--color-muted)] sm:text-right">
                  {t('assistant_telegram_hint')}
                </p>
              )}
            </div>
          )}
        </div>
      </section>

      {/* State 1: Checking /v1/status */}
      {isCheckingStatus ? (
        <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-6">
          <div className="flex items-center gap-2.5 text-sm text-[var(--color-muted)]">
            <Loader2 className="h-4 w-4 animate-spin text-[var(--color-accent)]" />
            <span>{t('assistant_bot_checking')}</span>
          </div>
          <div className="mt-4 grid grid-cols-1 gap-3 lg:grid-cols-2">
            {TIME_OF_DAY_SLOTS.map((slot) => (
              <div
                key={slot}
                className="h-36 rounded-xl border border-[var(--color-line)]/70 bg-[var(--color-field)]/50 animate-pulse"
              />
            ))}
          </div>
        </div>
      ) : statusError ? (
        /* State 2: Status check error */
        <ChatErrorBanner
          message={statusError}
          onRetry={() => void checkBotStatus('initial')}
        />
      ) : !isJoined ? (
        /* State 3: Not joined yet -> show Join flow, keep prompt editors hidden until joined */
        <section className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-5 sm:p-6">
          {pendingJoinUrl ? (
            <div className="space-y-4">
              <div>
                <h3 className="text-base font-semibold text-[var(--color-ink)]">
                  {t('assistant_bot_pending_title')}
                </h3>
                <p className="mt-1 text-sm leading-relaxed text-[var(--color-muted)]">
                  {t('assistant_bot_pending_desc')}
                </p>
              </div>

              <div className="flex flex-wrap items-center gap-2.5">
                <a
                  href={pendingJoinUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="inline-flex h-10 items-center justify-center gap-2 rounded-xl bg-[#229ED9] px-4 text-sm font-semibold text-white whitespace-nowrap transition-opacity hover:opacity-92"
                >
                  <TelegramIcon className="h-4 w-4 shrink-0" />
                  <span>{t('assistant_bot_open_telegram')}</span>
                  <ExternalLink className="h-3.5 w-3.5 shrink-0 opacity-85" />
                </a>

                <button
                  type="button"
                  disabled={isRefreshing || isCheckingStatus}
                  onClick={() => void checkBotStatus('manual')}
                  className="inline-flex h-10 items-center justify-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-4 text-sm font-medium text-[var(--color-ink)] whitespace-nowrap transition-colors hover:bg-[var(--color-field)] disabled:opacity-50 cursor-pointer"
                >
                  <RefreshCw
                    className={`h-4 w-4 ${isRefreshing ? 'animate-spin' : ''}`}
                  />
                  <span>{t('assistant_bot_check_status')}</span>
                </button>
              </div>
            </div>
          ) : (
            <div className="space-y-4">
              <div>
                <h3 className="text-base font-semibold text-[var(--color-ink)]">
                  {t('assistant_bot_join_card_title')}
                </h3>
                <p className="mt-1 text-sm leading-relaxed text-[var(--color-muted)]">
                  {t('assistant_bot_join_card_desc')}
                </p>
              </div>

              <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4 border-t border-[var(--color-line)]/70 pt-4">
                {SLOT_CONFIG.map((item) => {
                  const Icon = item.icon;
                  return (
                    <div
                      key={item.slot}
                      className="flex items-start gap-2 rounded-xl border border-[var(--color-line)]/80 bg-[var(--color-surface)] p-3"
                    >
                      <Icon className="mt-0.5 h-4 w-4 shrink-0 text-[var(--color-accent)]" />
                      <div className="min-w-0">
                        <p className="text-sm font-semibold text-[var(--color-ink)]">
                          {t(item.labelKey)}
                        </p>
                        <p className="text-xs text-[var(--color-muted)] tabular-nums">
                          {t(item.hoursKey)}
                        </p>
                      </div>
                    </div>
                  );
                })}
              </div>

              <div className="pt-1">
                <button
                  type="button"
                  disabled={isJoining}
                  onClick={() => void handleJoinBot()}
                  className="inline-flex h-10 items-center justify-center gap-2 rounded-xl bg-[#229ED9] px-4 text-sm font-semibold text-white whitespace-nowrap transition-opacity hover:opacity-92 disabled:opacity-50 cursor-pointer"
                >
                  {isJoining ? (
                    <Loader2 className="h-4 w-4 animate-spin shrink-0" />
                  ) : (
                    <TelegramIcon className="h-4 w-4 shrink-0" />
                  )}
                  <span>
                    {isJoining
                      ? t('assistant_bot_joining')
                      : t('assistant_bot_join_btn')}
                  </span>
                </button>
              </div>
            </div>
          )}
        </section>
      ) : isLoadingPrompts ? (
        /* State 4a: Joined -> loading all prompts */
        <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-6">
          <div className="flex items-center gap-2.5 text-sm text-[var(--color-muted)]">
            <Loader2 className="h-4 w-4 animate-spin text-[var(--color-accent)]" />
            <span>{t('assistant_loading')}</span>
          </div>
          <div className="mt-4 grid grid-cols-1 gap-4 lg:grid-cols-2">
            {TIME_OF_DAY_SLOTS.map((slot) => (
              <div
                key={slot}
                className="h-56 rounded-xl border border-[var(--color-line)]/70 bg-[var(--color-field)]/50 animate-pulse"
              />
            ))}
          </div>
        </div>
      ) : promptsError ? (
        /* State 4b: Joined -> prompts load error */
        <ChatErrorBanner
          message={promptsError}
          onRetry={() => void loadPrompts()}
        />
      ) : (
        /* State 4c: Joined -> show ALL 4 prompt text editors */
        <section className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h3 className="text-sm sm:text-base font-semibold text-[var(--color-ink)]">
              {t('assistant_prompts_heading')}
            </h3>

            {dirtyUpsertSlots.length > 1 && (
              <button
                type="button"
                disabled={isPromptBusy}
                onClick={() => void handleBatchSave()}
                className="inline-flex h-9 items-center justify-center gap-2 rounded-xl bg-[var(--color-accent)] px-3.5 text-xs sm:text-sm font-semibold text-[var(--color-on-accent)] whitespace-nowrap transition-opacity hover:opacity-90 disabled:opacity-45 cursor-pointer"
              >
                {isBatchSaving ? (
                  <Loader2 className="h-4 w-4 animate-spin" />
                ) : (
                  <Check className="h-4 w-4" />
                )}
                <span>
                  {isBatchSaving
                    ? t('assistant_saving')
                    : t('assistant_save_all', {
                        count: dirtyUpsertSlots.length,
                      })}
                </span>
              </button>
            )}
          </div>

          <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
            {SLOT_CONFIG.map((item) => {
              const Icon = item.icon;
              const saved = savedSlots[item.slot];
              const draft = drafts[item.slot];
              const dirty = isSlotDirty(saved, draft);
              const trimmedLen = draft.prompt.trim().length;
              const isNow = currentWindowSlot === item.slot;
              const isSavingThis = savingSlot === item.slot;
              const isDeletingThis = deletingSlot === item.slot;
              const isTogglingThis = togglingSlot === item.slot;
              const errorMsg = slotErrors[item.slot];
              const updatedLabel = formatUpdatedTimestamp(saved?.updatedAt, language);
              const textareaId = `assistant-prompt-${item.slot}`;
              const switchLabelId = `assistant-toggle-${item.slot}`;

              let statusText = t('assistant_status_empty');
              let statusClass = 'text-[var(--color-muted)]';
              if (dirty) {
                statusText = t('assistant_status_unsaved');
                statusClass = 'text-[var(--color-badge)] font-medium';
              } else if (saved) {
                statusText = saved.isActive
                  ? t('assistant_status_active')
                  : t('assistant_status_paused');
                statusClass = saved.isActive
                  ? 'text-emerald-700 dark:text-emerald-400 font-medium'
                  : 'text-[var(--color-muted)]';
              }

              return (
                <article
                  key={item.slot}
                  className={`flex flex-col rounded-2xl border bg-[var(--color-card)] p-4 sm:p-5 shadow-[0_2px_10px_rgba(15,23,42,0.03)] ${
                    isNow
                      ? 'border-[var(--color-accent)] ring-1 ring-[var(--color-accent)]/20'
                      : 'border-[var(--color-line)]'
                  }`}
                >
                  {/* Card Header */}
                  <div className="flex items-start justify-between gap-3 border-b border-[var(--color-line)]/70 pb-3">
                    <div className="flex min-w-0 items-start gap-2.5">
                      <div
                        className={`mt-0.5 flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border ${
                          isNow
                            ? 'border-[var(--color-accent)]/30 bg-[var(--color-accent-soft)] text-[var(--color-accent)]'
                            : 'border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-badge)]'
                        }`}
                      >
                        <Icon className="h-4 w-4" />
                      </div>
                      <div className="min-w-0">
                        <div className="flex flex-wrap items-center gap-x-2">
                          <h4 className="text-sm sm:text-base font-semibold text-[var(--color-ink)]">
                            {t(item.labelKey)}
                          </h4>
                          <span className="text-xs text-[var(--color-muted)] tabular-nums">
                            {t(item.hoursKey)}
                          </span>
                          {isNow && (
                            <span className="text-xs font-semibold text-[var(--color-badge)]">
                              · {t('assistant_active_now')}
                            </span>
                          )}
                        </div>
                        <div className="mt-0.5 flex flex-wrap items-center gap-x-2 text-xs tabular-nums">
                          <span className={statusClass}>{statusText}</span>
                          {updatedLabel && (
                            <>
                              <span aria-hidden="true" className="text-[var(--color-muted)]">
                                ·
                              </span>
                              <span className="text-[var(--color-muted)]">
                                {t('assistant_updated_at', { time: updatedLabel })}
                              </span>
                            </>
                          )}
                        </div>
                      </div>
                    </div>

                    <div className="flex shrink-0 items-center gap-2">
                      <span id={switchLabelId} className="sr-only">
                        {t(item.labelKey)} — {t('assistant_toggle_label')}
                      </span>
                      <button
                        type="button"
                        role="switch"
                        aria-checked={draft.isActive}
                        aria-labelledby={switchLabelId}
                        disabled={isPromptBusy}
                        onClick={() => void handleToggleSlotActive(item.slot)}
                        className={`relative inline-flex h-6 w-11 shrink-0 items-center rounded-full border transition-colors cursor-pointer disabled:opacity-50 ${
                          draft.isActive
                            ? 'border-[var(--color-accent)] bg-[var(--color-accent)]'
                            : 'border-[var(--color-line)] bg-[var(--color-field)]'
                        }`}
                      >
                        <span
                          className={`inline-flex h-4 w-4 items-center justify-center rounded-full bg-white shadow-sm transition-transform ${
                            draft.isActive ? 'translate-x-5.5' : 'translate-x-0.5'
                          }`}
                        >
                          {isTogglingThis && (
                            <Loader2 className="h-2.5 w-2.5 animate-spin text-[var(--color-accent)]" />
                          )}
                        </span>
                      </button>
                    </div>
                  </div>

                  {/* Prompt Textarea */}
                  <div className="mt-3.5 flex-1">
                    <div className="flex items-center justify-between gap-2">
                      <label
                        htmlFor={textareaId}
                        className="text-xs font-medium text-[var(--color-ink)]"
                      >
                        {t('assistant_prompt_label')}
                      </label>
                      <span
                        className={`text-xs tabular-nums ${
                          draft.prompt.length >= MAX_PROMPT_CHARS
                            ? 'font-medium text-red-600 dark:text-red-400'
                            : 'text-[var(--color-muted)]'
                        }`}
                      >
                        {t('assistant_char_count', {
                          count: draft.prompt.length,
                          max: MAX_PROMPT_CHARS,
                        })}
                      </span>
                    </div>

                    <textarea
                      id={textareaId}
                      rows={4}
                      maxLength={MAX_PROMPT_CHARS}
                      disabled={isPromptBusy}
                      value={draft.prompt}
                      onChange={(e) =>
                        updateDraft(item.slot, { prompt: e.target.value })
                      }
                      placeholder={t('assistant_prompt_placeholder')}
                      className="mt-1.5 w-full resize-y rounded-xl border border-[var(--color-line)] bg-[var(--color-field)]/70 p-3 text-sm leading-relaxed text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-60"
                    />

                    {errorMsg && (
                      <p className="mt-1 text-xs font-medium text-red-600 dark:text-red-400">
                        {errorMsg}
                      </p>
                    )}

                    {/* Quick-start template ideas */}
                    <div className="mt-2.5 space-y-1.5">
                      <p className="text-[11px] font-medium text-[var(--color-muted)]">
                        {t('assistant_templates_label')}
                      </p>
                      <div className="space-y-1.5">
                        {item.templateKeys.map((tplKey) => {
                          const text = t(tplKey);
                          return (
                            <button
                              key={tplKey}
                              type="button"
                              disabled={isPromptBusy}
                              onClick={() => updateDraft(item.slot, { prompt: text })}
                              className="group flex w-full items-start justify-between gap-2 rounded-lg border border-[var(--color-line)]/80 bg-[var(--color-surface)] px-2.5 py-2 text-left transition-colors hover:border-[var(--color-accent)]/60 hover:bg-[var(--color-accent-soft)]/35 cursor-pointer disabled:opacity-50"
                            >
                              <span className="min-w-0 flex-1 line-clamp-2 text-xs leading-snug text-[var(--color-ink)] break-words">
                                {text}
                              </span>
                              <span className="shrink-0 text-xs font-semibold text-[var(--color-badge)] group-hover:underline">
                                {t('assistant_use_template')}
                              </span>
                            </button>
                          );
                        })}
                      </div>
                    </div>
                  </div>

                  {/* Per-slot Action Bar */}
                  <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-[var(--color-line)]/70 pt-3">
                    <div className="flex flex-wrap items-center gap-2">
                      <button
                        type="button"
                        disabled={
                          isPromptBusy ||
                          trimmedLen === 0 ||
                          (!dirty && saved !== null)
                        }
                        onClick={() => void handleSaveSlot(item.slot)}
                        className="inline-flex h-9 items-center justify-center gap-1.5 rounded-xl bg-[var(--color-accent)] px-3.5 text-xs sm:text-sm font-semibold text-[var(--color-on-accent)] whitespace-nowrap transition-opacity hover:opacity-90 disabled:opacity-45 cursor-pointer"
                      >
                        {isSavingThis ? (
                          <Loader2 className="h-3.5 w-3.5 animate-spin" />
                        ) : (
                          <Save className="h-3.5 w-3.5" />
                        )}
                        <span>
                          {isSavingThis
                            ? t('assistant_saving')
                            : t('assistant_save_slot')}
                        </span>
                      </button>

                      <button
                        type="button"
                        disabled={isPromptBusy || trimmedLen === 0}
                        onClick={() => onRunInResearchAgent(draft.prompt.trim())}
                        className="inline-flex h-9 items-center justify-center gap-1.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-3 text-xs font-medium text-[var(--color-ink)] whitespace-nowrap transition-colors hover:bg-[var(--color-field)] disabled:opacity-45 cursor-pointer"
                      >
                        <Play className="h-3.5 w-3.5" />
                        <span>{t('assistant_test_research')}</span>
                      </button>
                    </div>

                    {saved && (
                      <div className="flex items-center gap-1.5">
                        {confirmDeleteSlot === item.slot ? (
                          <>
                            <button
                              type="button"
                              disabled={isPromptBusy}
                              onClick={() => void handleDeleteSlot(item.slot)}
                              className="inline-flex h-8 items-center gap-1 rounded-lg bg-red-600 px-2.5 text-xs font-semibold text-white whitespace-nowrap transition-opacity hover:opacity-90 disabled:opacity-50 cursor-pointer"
                            >
                              {isDeletingThis ? (
                                <Loader2 className="h-3 w-3 animate-spin" />
                              ) : (
                                <Trash2 className="h-3 w-3" />
                              )}
                              <span>{t('assistant_confirm_delete')}</span>
                            </button>
                            <button
                              type="button"
                              disabled={isPromptBusy}
                              onClick={() => setConfirmDeleteSlot(null)}
                              className="inline-flex h-8 items-center rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] px-2.5 text-xs font-medium text-[var(--color-ink)] whitespace-nowrap transition-colors hover:bg-[var(--color-field)] cursor-pointer"
                            >
                              {t('assistant_cancel')}
                            </button>
                          </>
                        ) : (
                          <button
                            type="button"
                            disabled={isPromptBusy}
                            onClick={() => setConfirmDeleteSlot(item.slot)}
                            className="inline-flex h-8 items-center gap-1 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] px-2.5 text-xs font-medium text-red-600 dark:text-red-400 whitespace-nowrap transition-colors hover:bg-red-500/10 disabled:opacity-50 cursor-pointer"
                          >
                            <Trash2 className="h-3 w-3" />
                            <span>{t('assistant_delete')}</span>
                          </button>
                        )}
                      </div>
                    )}
                  </div>
                </article>
              );
            })}
          </div>
        </section>
      )}
    </div>
  );
}
