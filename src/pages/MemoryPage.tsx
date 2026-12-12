import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  Loader2,
  Lock,
  RefreshCw,
  RotateCcw,
  Save,
  Trash2,
} from 'lucide-react';
import { AiAssistantIcon } from '../components/AiAssistantIcon';
import { MemoryTagEditor, WeightedSignalList } from '../components/MemoryPanels';
import { useApp } from '../context/AppContext';
import { ApiException, MemoryRepository } from '../services/repositories';
import type { MemoryProfile, MemorySettings, MemoryStats } from '../types/models';
import {
  clampPersonalizationStrength,
  clampRetainDays,
  DEFAULT_MEMORY_SETTINGS,
  formatStrengthPercent,
  isMemorySettingsDirty,
  RETENTION_PRESET_DAYS,
  toRankedMemoryWeights,
} from '../utils/memoryUtils';

const EMPTY_PROFILE: MemoryProfile = {
  hasProfile: false,
  interestKeywords: {},
  sourceAffinity: {},
  categoryWeights: {},
  timePreference: {},
  version: 0,
};

const EMPTY_STATS: MemoryStats = {
  clicksLast30Days: 0,
  searchesLast30Days: 0,
  hasLongTermProfile: false,
  learnedKeywordsCount: 0,
  profileVersion: 0,
};

export function MemoryPage() {
  const { user, openAuthDialog, showToast, onlineRecoveryCount, t } = useApp();

  const [settings, setSettings] = useState<MemorySettings>(DEFAULT_MEMORY_SETTINGS);
  const [initialSettings, setInitialSettings] = useState<MemorySettings>(
    DEFAULT_MEMORY_SETTINGS,
  );
  const [retainInput, setRetainInput] = useState<string>(
    String(DEFAULT_MEMORY_SETTINGS.retainDays),
  );
  const [profile, setProfile] = useState<MemoryProfile>(EMPTY_PROFILE);
  const [stats, setStats] = useState<MemoryStats>(EMPTY_STATS);

  const [loading, setLoading] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [loadErrorAuth, setLoadErrorAuth] = useState(false);

  const [saving, setSaving] = useState(false);
  const [saveError, setSaveError] = useState<string | null>(null);

  const [forgetDialogOpen, setForgetDialogOpen] = useState(false);
  const [forgetting, setForgetting] = useState(false);
  const [forgetError, setForgetError] = useState<string | null>(null);

  const requestIdRef = useRef(0);
  const isSignedIn = user !== null;

  const loadAll = useCallback(async () => {
    const reqId = ++requestIdRef.current;
    setLoading(true);
    setLoadError(null);
    setLoadErrorAuth(false);
    setSaveError(null);
    setForgetError(null);

    try {
      const [nextSettings, nextProfile, nextStats] = await Promise.all([
        MemoryRepository.getSettings(),
        MemoryRepository.getProfile(),
        MemoryRepository.getStats(),
      ]);
      if (reqId !== requestIdRef.current) return;
      setSettings(nextSettings);
      setInitialSettings(nextSettings);
      setRetainInput(String(nextSettings.retainDays));
      setProfile(nextProfile);
      setStats(nextStats);
    } catch (err) {
      if (reqId !== requestIdRef.current) return;
      const isAuthErr = err instanceof ApiException && err.statusCode === 401;
      setLoadErrorAuth(isAuthErr);
      const msg = err instanceof Error ? err.message.trim() : '';
      setLoadError(msg || t('memory_load_error'));
    } finally {
      if (reqId === requestIdRef.current) {
        setLoading(false);
      }
    }
  }, [t]);

  useEffect(() => {
    if (!isSignedIn) {
      requestIdRef.current += 1;
      setLoading(false);
      setLoadError(null);
      setLoadErrorAuth(false);
      setSaveError(null);
      setForgetError(null);
      setForgetDialogOpen(false);
      setSettings(DEFAULT_MEMORY_SETTINGS);
      setInitialSettings(DEFAULT_MEMORY_SETTINGS);
      setRetainInput(String(DEFAULT_MEMORY_SETTINGS.retainDays));
      setProfile(EMPTY_PROFILE);
      setStats(EMPTY_STATS);
      return;
    }
    void loadAll();
  }, [isSignedIn, user?.userId, loadAll]);

  const loadErrorRef = useRef(loadError);
  loadErrorRef.current = loadError;
  const loadingRef = useRef(loading);
  loadingRef.current = loading;

  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    if (isSignedIn && loadErrorRef.current && !loadingRef.current) {
      void loadAll();
    }
  }, [isSignedIn, loadAll, onlineRecoveryCount]);

  useEffect(() => {
    if (!forgetDialogOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !forgetting) {
        setForgetDialogOpen(false);
      }
    };
    document.addEventListener('keydown', onKeyDown);
    return () => document.removeEventListener('keydown', onKeyDown);
  }, [forgetDialogOpen, forgetting]);

  const isDirty = useMemo(
    () => isMemorySettingsDirty(settings, initialSettings),
    [settings, initialSettings],
  );

  const rankedKeywords = useMemo(
    () => toRankedMemoryWeights(profile.interestKeywords, 10),
    [profile.interestKeywords],
  );
  const rankedSources = useMemo(
    () => toRankedMemoryWeights(profile.sourceAffinity, 8),
    [profile.sourceAffinity],
  );
  const rankedCategories = useMemo(
    () => toRankedMemoryWeights(profile.categoryWeights, 8),
    [profile.categoryWeights],
  );
  const rankedTime = useMemo(
    () => toRankedMemoryWeights(profile.timePreference, 6),
    [profile.timePreference],
  );

  const hasAnyLearnedSignals =
    profile.hasProfile ||
    rankedKeywords.length > 0 ||
    rankedSources.length > 0 ||
    rankedCategories.length > 0 ||
    rankedTime.length > 0;

  const handleSaveSettings = async (e: React.FormEvent) => {
    e.preventDefault();
    if (saving || loading || !isDirty) return;

    const normalized: MemorySettings = {
      ...settings,
      personalizationStrength: clampPersonalizationStrength(
        settings.personalizationStrength,
      ),
      retainDays: clampRetainDays(settings.retainDays),
    };

    setSaving(true);
    setSaveError(null);

    try {
      const updated = await MemoryRepository.updateSettings(normalized);
      setSettings(updated);
      setInitialSettings(updated);
      setRetainInput(String(updated.retainDays));
      showToast(t('memory_saved_toast'));
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      setSaveError(msg || t('memory_save_error'));
    } finally {
      setSaving(false);
    }
  };

  const handleDiscard = () => {
    setSettings(initialSettings);
    setRetainInput(String(initialSettings.retainDays));
    setSaveError(null);
  };

  const handleConfirmForget = async () => {
    if (forgetting) return;
    setForgetting(true);
    setForgetError(null);

    try {
      await MemoryRepository.resetProfile();
      setForgetDialogOpen(false);
      showToast(t('memory_forget_success'));

      // Refresh learned profile & stats from server; fall back cleanly to cleared state
      try {
        const [freshProfile, freshStats] = await Promise.all([
          MemoryRepository.getProfile(),
          MemoryRepository.getStats(),
        ]);
        setProfile(freshProfile);
        setStats(freshStats);
      } catch {
        setProfile(EMPTY_PROFILE);
        setStats((prev) => ({
          ...prev,
          hasLongTermProfile: false,
          learnedKeywordsCount: 0,
          profileVersion: 0,
        }));
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      setForgetError(msg || t('memory_forget_error'));
      setForgetDialogOpen(false);
    } finally {
      setForgetting(false);
    }
  };

  const handleRetainInputChange = (raw: string) => {
    setRetainInput(raw);
    const parsed = parseInt(raw, 10);
    if (Number.isFinite(parsed) && parsed >= 1 && parsed <= 365) {
      setSettings((prev) => ({ ...prev, retainDays: parsed }));
    }
  };

  const handleRetainInputBlur = () => {
    const parsed = parseInt(retainInput, 10);
    const clamped = clampRetainDays(Number.isFinite(parsed) ? parsed : settings.retainDays);
    setRetainInput(String(clamped));
    setSettings((prev) => ({ ...prev, retainDays: clamped }));
  };

  const strengthPercentNum = Math.round(
    clampPersonalizationStrength(settings.personalizationStrength) * 100,
  );
  const strengthLabel =
    strengthPercentNum <= 25
      ? t('memory_strength_low')
      : strengthPercentNum <= 70
        ? t('memory_strength_balanced')
        : t('memory_strength_high');

  return (
    <div className="h-full w-full overflow-y-auto">
      <div className="page-enter mx-auto w-full max-w-[1160px] px-4 py-7 pb-14 sm:px-6 lg:px-8">
      {/* Page Header */}
      <div className="flex flex-wrap items-start justify-between gap-4 pb-6 border-b border-[var(--color-line)]">
        <div className="flex items-start gap-3.5 max-w-2xl">
          <div className="mt-0.5 flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
            <AiAssistantIcon className="h-5 w-5" />
          </div>
          <div>
            <h1 className="text-2xl sm:text-[28px] font-bold tracking-tight text-[var(--color-ink)] [text-wrap:balance]">
              {t('memory_page_title')}
            </h1>
            <p className="mt-1.5 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('memory_page_subtitle')}
            </p>
          </div>
        </div>

        {isSignedIn && (
          <button
            type="button"
            data-testid="memory-refresh-btn"
            disabled={loading || saving || forgetting}
            onClick={() => void loadAll()}
            className="inline-flex h-9 items-center gap-2 rounded-lg border border-[var(--color-line)] bg-[var(--color-card)] px-3.5 text-xs font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer whitespace-nowrap shrink-0 disabled:opacity-50"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? 'animate-spin' : ''}`} />
            <span>{t('memory_refresh')}</span>
          </button>
        )}
      </div>

      {/* Signed-out Gate */}
      {!isSignedIn ? (
        <section
          data-testid="memory-signin-gate"
          className="mt-8 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-8 sm:p-10 text-center max-w-xl mx-auto shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
        >
          <div className="mx-auto flex h-11 w-11 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
            <Lock className="h-5 w-5" />
          </div>
          <h2 className="mt-4 text-lg font-semibold text-[var(--color-ink)]">
            {t('memory_signin_title')}
          </h2>
          <p className="mt-2 text-sm leading-relaxed text-[var(--color-muted)]">
            {t('memory_signin_desc')}
          </p>
          <button
            type="button"
            data-testid="memory-signin-btn"
            onClick={() => openAuthDialog('signIn')}
            className="mt-6 inline-flex h-10 items-center justify-center rounded-full bg-[var(--color-accent)] px-6 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 cursor-pointer whitespace-nowrap"
          >
            {t('memory_signin_cta')}
          </button>
        </section>
      ) : loading ? (
        /* Loading Skeleton */
        <div data-testid="memory-loading" className="mt-6 space-y-6">
          <div className="grid grid-cols-2 gap-4 lg:grid-cols-4 rounded-2xl border border-[var(--color-line)] bg-[var(--color-field)]/50 p-5">
            {Array.from({ length: 4 }).map((_, idx) => (
              <div key={idx} className="space-y-2 animate-pulse">
                <div className="h-3 w-24 rounded bg-[var(--color-line)]" />
                <div className="h-7 w-16 rounded bg-[var(--color-line)]" />
              </div>
            ))}
          </div>
          <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
            <div className="lg:col-span-7 h-96 rounded-2xl border border-[var(--color-line)] bg-[var(--color-field)]/40 animate-pulse" />
            <div className="lg:col-span-5 h-96 rounded-2xl border border-[var(--color-line)] bg-[var(--color-field)]/40 animate-pulse" />
          </div>
        </div>
      ) : loadError ? (
        /* Load Error State */
        <section
          role="alert"
          data-testid="memory-load-error"
          className="mt-8 rounded-2xl border border-[var(--color-danger)]/30 bg-[var(--color-danger)]/[0.05] p-6 max-w-xl"
        >
          <div className="flex items-start gap-3">
            <AlertCircle className="h-5 w-5 shrink-0 text-[var(--color-danger)] mt-0.5" />
            <div className="min-w-0 flex-1">
              <p className="text-sm font-medium text-[var(--color-danger)]">{loadError}</p>
              <div className="mt-4 flex flex-wrap items-center gap-2.5">
                <button
                  type="button"
                  onClick={() => void loadAll()}
                  className="inline-flex h-9 items-center gap-1.5 rounded-lg bg-[var(--color-accent)] px-4 text-xs font-semibold text-[var(--color-on-accent)] hover:opacity-90 cursor-pointer"
                >
                  <RefreshCw className="h-3.5 w-3.5" />
                  <span>{t('retry')}</span>
                </button>
                {loadErrorAuth && (
                  <button
                    type="button"
                    onClick={() => openAuthDialog('signIn')}
                    className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-card)] px-4 text-xs font-semibold text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
                  >
                    <span>{t('sign_in')}</span>
                  </button>
                )}
              </div>
            </div>
          </div>
        </section>
      ) : (
        /* Main Authenticated Workspace */
        <div className="mt-6 space-y-8">
          {/* 30-Day Activity Summary Strip (GET /memory/stats) */}
          <section
            data-testid="memory-stats-strip"
            aria-label={t('memory_page_title')}
            className="grid grid-cols-2 divide-y lg:divide-y-0 lg:divide-x divide-[var(--color-line)] rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_2px_10px_rgba(15,23,42,0.04)] lg:grid-cols-4"
          >
            <div className="p-4 sm:p-5">
              <div className="text-xs font-medium text-[var(--color-muted)]">
                {t('memory_stats_clicks')}
              </div>
              <div
                data-testid="memory-stat-clicks"
                className="mt-1.5 text-2xl font-bold tracking-tight tabular-nums text-[var(--color-ink)]"
              >
                {stats.clicksLast30Days}
              </div>
            </div>

            <div className="p-4 sm:p-5 border-l border-[var(--color-line)] lg:border-l-0">
              <div className="text-xs font-medium text-[var(--color-muted)]">
                {t('memory_stats_searches')}
              </div>
              <div
                data-testid="memory-stat-searches"
                className="mt-1.5 text-2xl font-bold tracking-tight tabular-nums text-[var(--color-ink)]"
              >
                {stats.searchesLast30Days}
              </div>
            </div>

            <div className="p-4 sm:p-5">
              <div className="text-xs font-medium text-[var(--color-muted)]">
                {t('memory_stats_keywords')}
              </div>
              <div
                data-testid="memory-stat-keywords"
                className="mt-1.5 text-2xl font-bold tracking-tight tabular-nums text-[var(--color-ink)]"
              >
                {stats.learnedKeywordsCount}
              </div>
            </div>

            <div className="p-4 sm:p-5 border-l border-[var(--color-line)] lg:border-l-0">
              <div className="text-xs font-medium text-[var(--color-muted)]">
                {t('memory_stats_profile')}
              </div>
              <div
                data-testid="memory-stat-profile"
                className="mt-2 text-sm font-semibold tabular-nums text-[var(--color-badge)]"
              >
                {stats.hasLongTermProfile
                  ? t('memory_stats_profile_active', {
                      version: stats.profileVersion || profile.version || 1,
                    })
                  : t('memory_stats_profile_none')}
              </div>
            </div>
          </section>

          {/* 2-Column Workspace: Personalization Settings + Learned Profile */}
          <div className="grid grid-cols-1 gap-8 lg:grid-cols-12 items-start">
            {/* Left Column: Personalization Settings (GET / PUT /memory/settings) */}
            <form
              onSubmit={handleSaveSettings}
              data-testid="memory-settings-form"
              className="lg:col-span-7 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
            >
              <div className="border-b border-[var(--color-line)] px-5 py-4 sm:px-6">
                <h2 className="text-base font-semibold text-[var(--color-ink)]">
                  {t('memory_settings_heading')}
                </h2>
                <p className="mt-0.5 text-xs text-[var(--color-muted)]">
                  {t('memory_settings_desc')}
                </p>
              </div>

              <div className="divide-y divide-[var(--color-line)] px-5 sm:px-6">
                {saveError && (
                  <div className="py-4">
                    <div
                      role="alert"
                      className="flex items-start gap-2.5 rounded-xl border border-[var(--color-danger)]/35 bg-[var(--color-danger)]/[0.06] px-3.5 py-2.5 text-xs text-[var(--color-danger)]"
                    >
                      <AlertCircle className="h-4 w-4 shrink-0 mt-0.5" />
                      <span>{saveError}</span>
                    </div>
                  </div>
                )}

                {/* Memory Enabled Toggle */}
                <div className="flex items-center justify-between gap-4 py-5">
                  <div className="min-w-0 flex-1">
                    <span className="block text-sm font-medium text-[var(--color-ink)]">
                      {t('memory_enabled_label')}
                    </span>
                    <span className="mt-0.5 block text-xs leading-relaxed text-[var(--color-muted)]">
                      {t('memory_enabled_desc')}
                    </span>
                  </div>
                  <button
                    type="button"
                    role="switch"
                    data-testid="memory-enabled-switch"
                    aria-checked={settings.memoryEnabled}
                    aria-label={t('memory_enabled_label')}
                    disabled={saving}
                    onClick={() =>
                      setSettings((prev) => ({
                        ...prev,
                        memoryEnabled: !prev.memoryEnabled,
                      }))
                    }
                    className={`relative inline-flex h-6 w-11 shrink-0 items-center rounded-full transition-colors duration-150 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--color-accent)] cursor-pointer disabled:opacity-50 ${
                      settings.memoryEnabled
                        ? 'bg-[var(--color-accent)]'
                        : 'bg-[var(--color-line)]'
                    }`}
                  >
                    <span
                      className={`inline-block h-4 w-4 rounded-full bg-white shadow-sm transition-transform duration-150 ${
                        settings.memoryEnabled ? 'translate-x-6' : 'translate-x-1'
                      }`}
                    />
                  </button>
                </div>

                {/* Personalization Strength Slider (0–1) */}
                <div className="py-5 space-y-3">
                  <div className="flex items-baseline justify-between gap-3">
                    <label
                      htmlFor="memory-strength-slider"
                      className="text-sm font-medium text-[var(--color-ink)]"
                    >
                      {t('memory_strength_label')}
                    </label>
                    <span
                      data-testid="memory-strength-value"
                      className="text-xs font-semibold tabular-nums text-[var(--color-badge)]"
                    >
                      {formatStrengthPercent(settings.personalizationStrength)} · {strengthLabel}
                    </span>
                  </div>
                  <p className="text-xs leading-relaxed text-[var(--color-muted)]">
                    {t('memory_strength_desc')}
                  </p>
                  <div className="pt-1">
                    <input
                      id="memory-strength-slider"
                      data-testid="memory-strength-slider"
                      type="range"
                      min={0}
                      max={100}
                      step={5}
                      disabled={saving}
                      value={strengthPercentNum}
                      onChange={(e) =>
                        setSettings((prev) => ({
                          ...prev,
                          personalizationStrength: clampPersonalizationStrength(
                            Number(e.target.value) / 100,
                          ),
                        }))
                      }
                      className="w-full accent-[var(--color-accent)] cursor-pointer disabled:opacity-50"
                    />
                    <div className="mt-1 flex justify-between text-[11px] tabular-nums text-[var(--color-muted)]">
                      <span>0%</span>
                      <span>50%</span>
                      <span>100%</span>
                    </div>
                  </div>
                </div>

                {/* History Retention Window (1–365 days) */}
                <div className="py-5 space-y-3">
                  <div className="flex flex-wrap items-baseline justify-between gap-2">
                    <label
                      htmlFor="memory-retain-days"
                      className="text-sm font-medium text-[var(--color-ink)]"
                    >
                      {t('memory_retain_label')}
                    </label>
                    <span className="text-xs tabular-nums text-[var(--color-muted)]">
                      {settings.retainDays} {t('memory_retain_days_unit')}
                    </span>
                  </div>
                  <p className="text-xs leading-relaxed text-[var(--color-muted)]">
                    {t('memory_retain_desc')}
                  </p>

                  <div className="flex flex-wrap items-center gap-2 pt-0.5">
                    <div
                      role="group"
                      aria-label={t('memory_retain_label')}
                      className="inline-flex items-center gap-1 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] p-1"
                    >
                      {RETENTION_PRESET_DAYS.map((days) => {
                        const active = settings.retainDays === days;
                        return (
                          <button
                            key={days}
                            type="button"
                            data-testid={`memory-retain-preset-${days}`}
                            disabled={saving}
                            onClick={() => {
                              setSettings((prev) => ({ ...prev, retainDays: days }));
                              setRetainInput(String(days));
                            }}
                            className={`rounded-md px-2.5 py-1.5 text-xs font-medium tabular-nums transition-colors cursor-pointer whitespace-nowrap disabled:opacity-50 ${
                              active
                                ? 'bg-[var(--color-accent)] text-[var(--color-on-accent)]'
                                : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                            }`}
                          >
                            {t('memory_retain_preset', { days })}
                          </button>
                        );
                      })}
                    </div>

                    <div className="flex items-center gap-1.5">
                      <input
                        id="memory-retain-days"
                        data-testid="memory-retain-input"
                        type="number"
                        min={1}
                        max={365}
                        disabled={saving}
                        value={retainInput}
                        onChange={(e) => handleRetainInputChange(e.target.value)}
                        onBlur={handleRetainInputBlur}
                        className="h-9 w-20 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] px-2.5 text-sm font-medium tabular-nums text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-50"
                      />
                      <span className="text-xs text-[var(--color-muted)]">
                        {t('memory_retain_days_unit')}
                      </span>
                    </div>
                  </div>
                </div>

                {/* Cross-Session Toggle */}
                <div className="flex items-center justify-between gap-4 py-5">
                  <div className="min-w-0 flex-1">
                    <span className="block text-sm font-medium text-[var(--color-ink)]">
                      {t('memory_cross_session_label')}
                    </span>
                    <span className="mt-0.5 block text-xs leading-relaxed text-[var(--color-muted)]">
                      {t('memory_cross_session_desc')}
                    </span>
                  </div>
                  <button
                    type="button"
                    role="switch"
                    data-testid="memory-cross-session-switch"
                    aria-checked={settings.allowCrossSession}
                    aria-label={t('memory_cross_session_label')}
                    disabled={saving}
                    onClick={() =>
                      setSettings((prev) => ({
                        ...prev,
                        allowCrossSession: !prev.allowCrossSession,
                      }))
                    }
                    className={`relative inline-flex h-6 w-11 shrink-0 items-center rounded-full transition-colors duration-150 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--color-accent)] cursor-pointer disabled:opacity-50 ${
                      settings.allowCrossSession
                        ? 'bg-[var(--color-accent)]'
                        : 'bg-[var(--color-line)]'
                    }`}
                  >
                    <span
                      className={`inline-block h-4 w-4 rounded-full bg-white shadow-sm transition-transform duration-150 ${
                        settings.allowCrossSession ? 'translate-x-6' : 'translate-x-1'
                      }`}
                    />
                  </button>
                </div>

                {/* Explicit Interests */}
                <div className="py-5">
                  <MemoryTagEditor
                    id="memory-explicit-interests"
                    testIdPrefix="memory-interests"
                    label={t('memory_interests_label')}
                    description={t('memory_interests_desc')}
                    placeholder={t('memory_interests_placeholder')}
                    items={settings.explicitInterests}
                    disabled={saving}
                    tone="neutral"
                    addLabel={t('memory_add_btn')}
                    removeLabel={(tag) => t('memory_remove_tag', { tag })}
                    duplicateMessage={(tag) => t('memory_tag_duplicate', { tag })}
                    limitMessage={t('memory_tag_limit')}
                    onChange={(next) =>
                      setSettings((prev) => ({ ...prev, explicitInterests: next }))
                    }
                  />
                </div>

                {/* Blocked Topics */}
                <div className="py-5">
                  <MemoryTagEditor
                    id="memory-blocked-topics"
                    testIdPrefix="memory-blocked"
                    label={t('memory_blocked_label')}
                    description={t('memory_blocked_desc')}
                    placeholder={t('memory_blocked_placeholder')}
                    items={settings.blockedTopics}
                    disabled={saving}
                    tone="blocked"
                    addLabel={t('memory_add_btn')}
                    removeLabel={(tag) => t('memory_remove_tag', { tag })}
                    duplicateMessage={(tag) => t('memory_tag_duplicate', { tag })}
                    limitMessage={t('memory_tag_limit')}
                    onChange={(next) =>
                      setSettings((prev) => ({ ...prev, blockedTopics: next }))
                    }
                  />
                </div>
              </div>

              {/* Form Footer Actions */}
              <div className="flex flex-wrap items-center justify-end gap-2.5 border-t border-[var(--color-line)] px-5 py-4 sm:px-6">
                {isDirty && (
                  <button
                    type="button"
                    data-testid="memory-discard-btn"
                    disabled={saving}
                    onClick={handleDiscard}
                    className="inline-flex h-10 items-center gap-1.5 rounded-full px-4 text-xs font-medium text-[var(--color-muted)] hover:bg-[var(--color-surface)] hover:text-[var(--color-ink)] transition-colors cursor-pointer whitespace-nowrap disabled:opacity-50"
                  >
                    <RotateCcw className="h-3.5 w-3.5" />
                    <span>{t('memory_discard_btn')}</span>
                  </button>
                )}

                <button
                  type="submit"
                  data-testid="memory-save-btn"
                  disabled={saving || !isDirty}
                  className="inline-flex h-10 items-center justify-center gap-2 rounded-full bg-[var(--color-accent)] px-5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 cursor-pointer whitespace-nowrap disabled:cursor-not-allowed disabled:opacity-40"
                >
                  {saving ? (
                    <>
                      <Loader2 className="h-4 w-4 animate-spin" />
                      <span>{t('memory_saving_btn')}</span>
                    </>
                  ) : (
                    <>
                      <Save className="h-4 w-4" />
                      <span>{t('memory_save_btn')}</span>
                    </>
                  )}
                </button>
              </div>
            </form>

            {/* Right Column: Learned Profile (GET / DELETE /memory/profile) */}
            <section
              data-testid="memory-profile-panel"
              aria-label={t('memory_profile_heading')}
              className="lg:col-span-5 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
            >
              <div className="border-b border-[var(--color-line)] px-5 py-4 sm:px-6">
                <div className="flex items-baseline justify-between gap-2">
                  <h2 className="text-base font-semibold text-[var(--color-ink)]">
                    {t('memory_profile_heading')}
                  </h2>
                  {profile.hasProfile && profile.version > 0 && (
                    <span className="text-xs font-mono tabular-nums text-[var(--color-muted)]">
                      v{profile.version}
                    </span>
                  )}
                </div>
                <p className="mt-0.5 text-xs text-[var(--color-muted)]">
                  {t('memory_profile_desc')}
                </p>
              </div>

              <div className="px-5 py-5 sm:px-6">
                {!hasAnyLearnedSignals ? (
                  <div
                    data-testid="memory-profile-empty"
                    className="py-6 text-left space-y-1.5"
                  >
                    <p className="text-sm font-medium text-[var(--color-ink)]">
                      {t('memory_profile_empty_title')}
                    </p>
                    <p className="text-xs leading-relaxed text-[var(--color-muted)]">
                      {t('memory_profile_empty_desc')}
                    </p>
                  </div>
                ) : (
                  <div className="space-y-6">
                    <WeightedSignalList
                      testId="memory-profile-keywords"
                      title={t('memory_profile_keywords')}
                      entries={rankedKeywords}
                      emptyText={t('memory_profile_section_empty')}
                    />
                    <div className="border-t border-[var(--color-line)] pt-5">
                      <WeightedSignalList
                        testId="memory-profile-sources"
                        title={t('memory_profile_sources')}
                        entries={rankedSources}
                        emptyText={t('memory_profile_section_empty')}
                      />
                    </div>
                    <div className="border-t border-[var(--color-line)] pt-5">
                      <WeightedSignalList
                        testId="memory-profile-categories"
                        title={t('memory_profile_categories')}
                        entries={rankedCategories}
                        emptyText={t('memory_profile_section_empty')}
                      />
                    </div>
                    <div className="border-t border-[var(--color-line)] pt-5">
                      <WeightedSignalList
                        testId="memory-profile-time"
                        title={t('memory_profile_time')}
                        entries={rankedTime}
                        emptyText={t('memory_profile_section_empty')}
                      />
                    </div>
                  </div>
                )}
              </div>

              {/* Forget Me Danger Footer */}
              <div className="border-t border-[var(--color-line)] px-5 py-4 sm:px-6 space-y-3">
                <div>
                  <h3 className="text-sm font-semibold text-[var(--color-ink)]">
                    {t('memory_forget_heading')}
                  </h3>
                  <p className="mt-1 text-xs leading-relaxed text-[var(--color-muted)]">
                    {t('memory_forget_desc')}
                  </p>
                </div>

                {forgetError && (
                  <p role="alert" className="text-xs text-[var(--color-danger)]">
                    {forgetError}
                  </p>
                )}

                <button
                  type="button"
                  data-testid="memory-forget-btn"
                  disabled={forgetting}
                  onClick={() => {
                    setForgetError(null);
                    setForgetDialogOpen(true);
                  }}
                  className="inline-flex h-9 items-center gap-2 rounded-lg border border-[var(--color-danger)]/40 bg-[var(--color-surface)] px-3.5 text-xs font-semibold text-[var(--color-danger)] transition-colors hover:bg-[var(--color-danger)]/10 cursor-pointer whitespace-nowrap disabled:opacity-50"
                >
                  <Trash2 className="h-3.5 w-3.5" />
                  <span>{t('memory_forget_btn')}</span>
                </button>
              </div>
            </section>
          </div>
        </div>
      )}

      {/* Confirm Forget Me Modal */}
      {forgetDialogOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-[1px]"
          onMouseDown={(e) => {
            if (e.target === e.currentTarget && !forgetting) {
              setForgetDialogOpen(false);
            }
          }}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="memory-forget-dialog-title"
            data-testid="memory-forget-dialog"
            className="w-full max-w-md rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] p-6 shadow-2xl"
          >
            <h3
              id="memory-forget-dialog-title"
              className="text-lg font-semibold text-[var(--color-ink)]"
            >
              {t('memory_forget_confirm_title')}
            </h3>
            <p className="mt-2 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('memory_forget_confirm_desc')}
            </p>
            <div className="mt-6 flex items-center justify-end gap-2.5">
              <button
                type="button"
                data-testid="memory-forget-cancel-btn"
                disabled={forgetting}
                onClick={() => setForgetDialogOpen(false)}
                className="h-9 rounded-lg px-4 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
              >
                {t('cancel')}
              </button>
              <button
                type="button"
                data-testid="memory-forget-confirm-btn"
                disabled={forgetting}
                onClick={() => void handleConfirmForget()}
                className="inline-flex h-9 items-center gap-2 rounded-lg bg-[var(--color-danger)] px-4 text-sm font-semibold text-white transition-opacity hover:opacity-90 cursor-pointer whitespace-nowrap disabled:opacity-50"
              >
                {forgetting ? (
                  <>
                    <Loader2 className="h-4 w-4 animate-spin" />
                    <span>{t('memory_forgetting_btn')}</span>
                  </>
                ) : (
                  <span>{t('memory_forget_confirm_action')}</span>
                )}
              </button>
            </div>
          </div>
        </div>
      )}
      </div>
    </div>
  );
}
