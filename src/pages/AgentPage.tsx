import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  ArrowUpRight,
  BrainCircuit,
  CheckCircle2,
  Circle,
  FileSearch,
  Globe,
  Loader2,
  MessageSquarePlus,
  Play,
  RefreshCw,
  RotateCcw,
  Search,
  ShieldCheck,
  Tag,
  TrendingUp,
} from 'lucide-react';
import aiBriefingBackdropImg from '../assets/images/ai_briefing_backdrop_1797057205099.jpg';
import aiIntelligenceCoreImg from '../assets/images/ai_intelligence_core_1797057201650.jpg';
import { useApp } from '../context/AppContext';
import { ApiException, BotRepository } from '../services/repositories';
import { NewsRepository } from '../services/repositories';
import { type ArticleData, getTopicLabel } from '../types/models';
import { isBotServiceComingSoonStatus } from '../utils/botStatusUtils';
import { AiAssistantIcon } from '../components/AiAssistantIcon';
import { ChatErrorBanner } from '../components/ChatWidgets';
import { MyAssistantPanel } from '../components/MyAssistantPanel';
import { ResultTile } from '../components/ResultTile';

type AgentMode = 'briefing' | 'verify' | 'trends';
type StepStatus = 'pending' | 'active' | 'done';

interface AgentStep {
  id: string;
  labelKey: string;
  status: StepStatus;
}

interface AgentRunResult {
  query: string;
  mode: AgentMode;
  articles: ArticleData[];
  trendingOverlapCount: number;
  topicId?: number;
  completedAt: string;
}

const MISSION_KEYS = [
  'agent_mission_1',
  'agent_mission_2',
  'agent_mission_3',
  'agent_mission_4',
] as const;

function buildSteps(mode: AgentMode): AgentStep[] {
  const steps: AgentStep[] = [
    { id: 'plan', labelKey: 'agent_step_plan', status: 'done' },
    { id: 'search', labelKey: 'agent_step_search', status: 'active' },
  ];
  if (mode === 'trends') {
    steps.push({ id: 'latest', labelKey: 'agent_step_latest', status: 'pending' });
  }
  steps.push({ id: 'synthesize', labelKey: 'agent_step_synthesize', status: 'pending' });
  return steps;
}

export function AgentPage() {
  const navigate = useNavigate();
  const {
    user,
    mustChangePassword,
    topics,
    loadTopics,
    setActiveTopicId,
    registerSearchSubmitHandler,
    onlineRecoveryCount,
    t,
  } = useApp();

  const canAccessAssistant = user !== null && !mustChangePassword;
  const [activeTab, setActiveTab] = useState<'assistant' | 'research'>(() =>
    canAccessAssistant ? 'assistant' : 'research',
  );
  const hasUserSelectedTabRef = useRef(false);
  const [mode, setMode] = useState<AgentMode>('briefing');
  const [taskInput, setTaskInput] = useState('');
  const [isRunning, setIsRunning] = useState(false);
  const [steps, setSteps] = useState<AgentStep[]>([]);
  const [activeQuery, setActiveQuery] = useState('');
  const [result, setResult] = useState<AgentRunResult | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [headerBgFailed, setHeaderBgFailed] = useState(false);
  const [coreImgFailed, setCoreImgFailed] = useState(false);
  const [botComingSoon, setBotComingSoon] = useState(false);
  const [checkingBotAvailability, setCheckingBotAvailability] = useState(false);
  const botCheckSeqRef = useRef(0);

  const checkBotAvailability = useCallback(async () => {
    if (!canAccessAssistant) {
      botCheckSeqRef.current += 1;
      setBotComingSoon(false);
      setCheckingBotAvailability(false);
      return;
    }
    const seq = ++botCheckSeqRef.current;
    setCheckingBotAvailability(true);
    try {
      await BotRepository.getStatus();
      if (seq === botCheckSeqRef.current) {
        setBotComingSoon(false);
      }
    } catch (err) {
      if (seq !== botCheckSeqRef.current) return;
      const statusCode = err instanceof ApiException ? err.statusCode : null;
      setBotComingSoon(isBotServiceComingSoonStatus(statusCode));
    } finally {
      if (seq === botCheckSeqRef.current) {
        setCheckingBotAvailability(false);
      }
    }
  }, [canAccessAssistant]);

  useEffect(() => {
    void checkBotAvailability();
  }, [checkBotAvailability, user?.userId, onlineRecoveryCount]);

  const selectTab = useCallback((tab: 'assistant' | 'research') => {
    hasUserSelectedTabRef.current = true;
    setActiveTab(tab);
  }, []);

  useEffect(() => {
    if (!canAccessAssistant) {
      hasUserSelectedTabRef.current = false;
      setActiveTab('research');
      return;
    }
    if (!hasUserSelectedTabRef.current) {
      setActiveTab('assistant');
    }
  }, [canAccessAssistant]);

  const runSeqRef = useRef(0);
  const isSignedInRef = useRef(user !== null);
  isSignedInRef.current = user !== null;

  const updateStep = useCallback((id: string, status: StepStatus) => {
    setSteps((prev) => prev.map((s) => (s.id === id ? { ...s, status } : s)));
  }, []);

  const runAgent = useCallback(
    async (rawQuery: string, overrideMode?: AgentMode) => {
      const q = rawQuery.trim();
      if (!q) return;

      const selectedMode = overrideMode ?? mode;
      const runId = ++runSeqRef.current;

      setActiveQuery(q);
      setTaskInput(q);
      setError(null);
      setResult(null);
      setIsRunning(true);
      setSteps(buildSteps(selectedMode));

      try {
        const topicIdArg = isSignedInRef.current ? undefined : 0;
        const searchRes = await NewsRepository.search(q, 20, topicIdArg);
        if (runId !== runSeqRef.current) return;

        updateStep('search', 'done');

        let trendingOverlapCount = 0;
        if (selectedMode === 'trends') {
          updateStep('latest', 'active');
          try {
            const latestRes = await NewsRepository.latest(1, 12, true);
            if (runId !== runSeqRef.current) return;
            trendingOverlapCount = latestRes.data.length;
          } catch {
            // Non-blocking enrichment
          }
          updateStep('latest', 'done');
        }

        updateStep('synthesize', 'active');

        if (searchRes.topicId !== undefined && isSignedInRef.current) {
          setActiveTopicId(searchRes.topicId);
          loadTopics();
        }

        updateStep('synthesize', 'done');

        setResult({
          query: q,
          mode: selectedMode,
          articles: searchRes.data ?? [],
          trendingOverlapCount,
          topicId: searchRes.topicId,
          completedAt: new Date().toISOString(),
        });
      } catch (err) {
        if (runId !== runSeqRef.current) return;
        const msg = err instanceof Error ? err.message.trim() : '';
        setError(msg || 'Failed to execute research task.');
      } finally {
        if (runId === runSeqRef.current) {
          setIsRunning(false);
        }
      }
    },
    [loadTopics, mode, setActiveTopicId, updateStep],
  );

  useEffect(() => {
    registerSearchSubmitHandler((q) => {
      selectTab('research');
      void runAgent(q);
    });
    return () => {
      registerSearchSubmitHandler(null);
    };
  }, [registerSearchSubmitHandler, runAgent, selectTab]);

  const agentRecoveryStateRef = useRef({ error, activeQuery, isRunning });
  agentRecoveryStateRef.current = { error, activeQuery, isRunning };

  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    const { error: currentErr, activeQuery: q, isRunning: running } = agentRecoveryStateRef.current;
    if (currentErr && q && !running) {
      void runAgent(q);
    }
  }, [onlineRecoveryCount, runAgent]);

  const handleFormSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    void runAgent(taskInput);
  };

  const resetTask = () => {
    runSeqRef.current += 1;
    setIsRunning(false);
    setActiveQuery('');
    setTaskInput('');
    setSteps([]);
    setResult(null);
    setError(null);
  };

  const continueInChat = () => {
    const q = result?.query ?? activeQuery;
    if (!q) return;
    if (result?.topicId !== undefined && user !== null) {
      setActiveTopicId(result.topicId);
      navigate(`/topics/${result.topicId}/entries?label=${encodeURIComponent(q)}`);
      return;
    }
    const params = new URLSearchParams({ q });
    navigate(`/search?${params.toString()}`);
  };

  const sourceCounts = useMemo(() => {
    if (!result) return [];
    const counts = new Map<string, number>();
    for (const a of result.articles) {
      const src = a.source?.trim();
      if (src) counts.set(src, (counts.get(src) ?? 0) + 1);
    }
    return Array.from(counts.entries()).sort((a, b) => b[1] - a[1]);
  }, [result]);

  const distinctSources = useMemo(
    () => sourceCounts.map(([name]) => name),
    [sourceCounts],
  );

  const modeOptions: Array<{
    id: AgentMode;
    label: string;
    desc: string;
    icon: React.ReactNode;
  }> = [
    {
      id: 'briefing',
      label: t('agent_mode_briefing'),
      desc: t('agent_mode_briefing_desc'),
      icon: <FileSearch className="h-4 w-4 shrink-0" />,
    },
    {
      id: 'verify',
      label: t('agent_mode_verify'),
      desc: t('agent_mode_verify_desc'),
      icon: <ShieldCheck className="h-4 w-4 shrink-0" />,
    },
    {
      id: 'trends',
      label: t('agent_mode_trends'),
      desc: t('agent_mode_trends_desc'),
      icon: <TrendingUp className="h-4 w-4 shrink-0" />,
    },
  ];

  const hasSessionOutput = isRunning || result !== null || error !== null;

  if (botComingSoon) {
    return (
      <div className="flex h-full w-full items-center justify-center overflow-y-auto px-4 py-8">
        <div className="w-full max-w-[440px] rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-7 sm:p-8 text-center shadow-[0_12px_32px_-12px_rgba(15,23,42,0.16)]">
          <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl border border-[var(--color-line)] bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
            <AiAssistantIcon className="h-7 w-7" />
          </div>
          <h1 className="mt-4 text-xl sm:text-2xl font-bold tracking-tight text-[var(--color-ink)]">
            {t('agent_coming_soon_title')}
          </h1>
          <p className="mt-2 text-sm leading-relaxed text-[var(--color-muted)]">
            {t('agent_coming_soon_desc')}
          </p>
          <div className="mt-6 flex items-center justify-center">
            <button
              type="button"
              disabled={checkingBotAvailability}
              onClick={() => void checkBotAvailability()}
              className="inline-flex h-10 items-center justify-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-4 text-sm font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] disabled:opacity-55 cursor-pointer"
            >
              <RefreshCw
                className={`h-4 w-4 ${checkingBotAvailability ? 'animate-spin' : ''}`}
              />
              <span>{t('retry')}</span>
            </button>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto flex w-full max-w-[960px] flex-col px-3 pt-4 pb-10 sm:px-6">
        {/* Obsidian AI Briefing Console Header */}
        <header className="relative overflow-hidden rounded-2xl border border-[#24304D] bg-[#080D1B] p-5 sm:p-6 text-white shadow-[0_12px_32px_-12px_rgba(15,23,42,0.42)]">
          {!headerBgFailed && (
            <img
              src={aiBriefingBackdropImg}
              alt=""
              aria-hidden="true"
              referrerPolicy="no-referrer"
              onError={() => setHeaderBgFailed(true)}
              className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-50"
            />
          )}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute inset-0"
            style={{
              background:
                'linear-gradient(125deg, rgba(8,13,27,0.9) 0%, rgba(15,23,42,0.62) 55%, rgba(8,13,27,0.92) 100%)',
            }}
          />

          <div className="relative z-10 flex flex-wrap items-start justify-between gap-3">
            <div className="flex min-w-0 flex-1 items-start gap-3.5">
              <div className="mt-0.5 flex h-12 w-12 shrink-0 items-center justify-center overflow-hidden rounded-xl border border-white/15 bg-[#0F172A]/85 shadow-md">
                {canAccessAssistant && activeTab === 'assistant' ? (
                  <AiAssistantIcon className="h-6 w-6 text-[#FDE68A]" />
                ) : !coreImgFailed ? (
                  <img
                    src={aiIntelligenceCoreImg}
                    alt={t('agent_title')}
                    referrerPolicy="no-referrer"
                    onError={() => setCoreImgFailed(true)}
                    className="h-full w-full object-cover"
                  />
                ) : (
                  <BrainCircuit className="h-6 w-6 text-[#FDE68A]" />
                )}
              </div>
              <div className="min-w-0 flex-1">
                <h1 className="text-xl sm:text-2xl font-bold tracking-tight text-white break-words">
                  {t('agent_title')}
                </h1>
                <p className="mt-1 max-w-2xl text-sm leading-relaxed text-slate-300 break-words">
                  {t('agent_subtitle')}
                </p>
              </div>
            </div>

            {activeTab === 'research' && hasSessionOutput && (
              <button
                type="button"
                onClick={resetTask}
                className="inline-flex h-9 shrink-0 items-center gap-1.5 rounded-xl border border-white/20 bg-white/10 px-3 text-xs sm:text-sm font-medium text-white backdrop-blur-sm transition-colors hover:bg-white/20 cursor-pointer"
              >
                <RotateCcw className="h-3.5 w-3.5" />
                <span>{t('agent_new_task')}</span>
              </button>
            )}
          </div>
        </header>

        {/* Authenticated Section Switcher: My Assistant first, then News Search (hidden for logged-out visitors) */}
        {canAccessAssistant && (
          <div
            role="tablist"
            aria-label={t('agent_title')}
            className="mt-4 inline-flex w-full sm:w-auto self-start items-center gap-1 rounded-xl border border-[var(--color-line)] bg-[var(--color-field)]/80 p-1"
          >
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === 'assistant'}
              onClick={() => selectTab('assistant')}
              className={`inline-flex flex-1 sm:flex-none h-9 items-center justify-center gap-2 rounded-lg px-3.5 text-sm font-medium whitespace-nowrap transition-all cursor-pointer ${
                activeTab === 'assistant'
                  ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-sm ring-1 ring-[var(--color-accent)]/25'
                  : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
              }`}
            >
              <AiAssistantIcon className={`h-4 w-4 shrink-0 ${activeTab === 'assistant' ? 'text-[var(--color-accent)]' : ''}`} />
              <span>{t('agent_tab_assistant')}</span>
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === 'research'}
              onClick={() => selectTab('research')}
              className={`inline-flex flex-1 sm:flex-none h-9 items-center justify-center gap-2 rounded-lg px-3.5 text-sm font-medium whitespace-nowrap transition-all cursor-pointer ${
                activeTab === 'research'
                  ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-sm ring-1 ring-[var(--color-accent)]/25'
                  : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
              }`}
            >
              <Search className={`h-4 w-4 shrink-0 ${activeTab === 'research' ? 'text-[var(--color-accent)]' : ''}`} />
              <span>{t('agent_tab_research')}</span>
            </button>
          </div>
        )}

        {canAccessAssistant && activeTab === 'assistant' ? (
          <MyAssistantPanel
            onRunInResearchAgent={(promptText) => {
              selectTab('research');
              void runAgent(promptText);
            }}
            onServiceUnavailableChange={setBotComingSoon}
          />
        ) : (
          <>
        {/* Agent Mode Selector */}
        <div className="mt-4 grid grid-cols-1 gap-2.5 sm:grid-cols-3">
          {modeOptions.map((opt) => {
            const active = mode === opt.id;
            return (
              <button
                key={opt.id}
                type="button"
                disabled={isRunning}
                onClick={() => setMode(opt.id)}
                className={`flex flex-col items-start rounded-xl border p-3.5 text-left transition-all cursor-pointer disabled:opacity-60 ${
                  active
                    ? 'border-[var(--color-accent)] bg-[var(--color-accent-soft)]/55 shadow-sm'
                    : 'border-[var(--color-line)] bg-[var(--color-card)] hover:border-[var(--color-accent)]/40 hover:bg-[var(--color-field)]/50'
                }`}
              >
                <div
                  className={`flex items-center gap-2 text-sm font-semibold ${
                    active ? 'text-[var(--color-badge)]' : 'text-[var(--color-ink)]'
                  }`}
                >
                  {opt.icon}
                  <span>{opt.label}</span>
                </div>
                <p className="mt-1 text-xs leading-snug text-[var(--color-muted)] break-words">
                  {opt.desc}
                </p>
              </button>
            );
          })}
        </div>

        {/* Agent Command Bar */}
        <form
          onSubmit={handleFormSubmit}
          className="ai-command-bar mt-4 flex flex-col gap-2 rounded-2xl border border-[var(--color-line)] p-2.5 sm:flex-row sm:items-center sm:p-2 focus-within:border-[var(--color-accent)] focus-within:ring-2 focus-within:ring-[var(--color-accent)]/15"
        >
          <div className="flex min-w-0 flex-1 items-center gap-2.5 px-2">
            <div className="flex h-7 w-7 shrink-0 items-center justify-center rounded-lg bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
              <AiAssistantIcon className="h-4 w-4" />
            </div>
            <input
              type="text"
              value={taskInput}
              disabled={isRunning}
              onChange={(e) => setTaskInput(e.target.value)}
              placeholder={t('agent_input_placeholder')}
              aria-label={t('agent_input_placeholder')}
              className="min-w-0 flex-1 bg-transparent py-2 text-sm sm:text-[15px] text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:outline-none disabled:opacity-60"
            />
          </div>
          <button
            type="submit"
            disabled={isRunning || !taskInput.trim()}
            className="inline-flex h-10 shrink-0 items-center justify-center gap-2 rounded-xl bg-[var(--color-accent)] px-4 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 disabled:opacity-45 cursor-pointer"
          >
            {isRunning ? (
              <Loader2 className="h-4 w-4 animate-spin" />
            ) : (
              <Play className="h-4 w-4" />
            )}
            <span>{isRunning ? t('agent_running') : t('agent_run')}</span>
          </button>
        </form>

        {/* Empty / Starter Missions State */}
        {!hasSessionOutput && (
          <div className="mt-6 space-y-6">
            <div>
              <h2 className="text-sm font-semibold text-[var(--color-ink)]">
                {t('agent_missions_label')}
              </h2>
              <div className="mt-2.5 grid grid-cols-1 gap-2.5 sm:grid-cols-2">
                {MISSION_KEYS.map((key) => {
                  const mission = t(key);
                  return (
                    <button
                      key={key}
                      type="button"
                      onClick={() => void runAgent(mission)}
                      className="group flex items-start justify-between gap-2.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-3.5 text-left transition-all hover:border-[var(--color-accent)]/60 hover:bg-[var(--color-accent-soft)]/30 cursor-pointer"
                    >
                      <span className="min-w-0 flex-1 text-sm font-medium leading-snug text-[var(--color-ink)] break-words">
                        {mission}
                      </span>
                      <ArrowUpRight className="mt-0.5 h-4 w-4 shrink-0 text-[var(--color-muted)] transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-[var(--color-accent)]" />
                    </button>
                  );
                })}
              </div>
            </div>

            {user !== null && topics.length > 0 && (
              <div>
                <h2 className="text-sm font-semibold text-[var(--color-ink)]">
                  {t('agent_saved_topics')}
                </h2>
                <div className="mt-2.5 flex flex-wrap gap-2">
                  {topics.slice(0, 6).map((topic, idx) => {
                    const label = getTopicLabel(topic);
                    return (
                      <button
                        key={`${topic.id ?? label}-${idx}`}
                        type="button"
                        onClick={() => void runAgent(label)}
                        className="inline-flex max-w-full items-center gap-1.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] px-3 py-2 text-xs sm:text-sm font-medium text-[var(--color-ink)] transition-colors hover:border-[var(--color-accent)]/60 hover:bg-[var(--color-field)] cursor-pointer"
                      >
                        <Tag className="h-3.5 w-3.5 shrink-0 text-[var(--color-accent)]" />
                        <span className="truncate">{label}</span>
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </div>
        )}

        {/* Active / Completed Agent Execution Trace */}
        {steps.length > 0 && (
          <div className="mt-5 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-5">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[var(--color-line)]/70 pb-3">
              <div className="flex items-center gap-2">
                <BrainCircuit className="h-4 w-4 text-[var(--color-accent)]" />
                <span className="text-sm font-semibold text-[var(--color-ink)]">
                  {t('agent_execution_plan')}
                </span>
              </div>
              {activeQuery && (
                <div className="flex min-w-0 items-center gap-2">
                  <span className="min-w-0 text-xs text-[var(--color-muted)] break-words [overflow-wrap:anywhere]">
                    {activeQuery}
                  </span>
                  {error && !isRunning && (
                    <button
                      type="button"
                      onClick={() => void runAgent(activeQuery)}
                      title={t('retry')}
                      aria-label={t('retry')}
                      className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full border border-[var(--color-danger)]/35 bg-[var(--color-danger)]/10 text-[var(--color-danger)] transition-colors hover:bg-[var(--color-danger)]/20 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
                    >
                      <RefreshCw className="h-3.5 w-3.5" />
                    </button>
                  )}
                </div>
              )}
            </div>

            <div className="mt-3 space-y-2.5">
              {steps.map((step) => (
                <div key={step.id} className="flex items-start gap-2.5 text-sm">
                  {step.status === 'done' ? (
                    <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[var(--color-accent)]" />
                  ) : step.status === 'active' ? (
                    <Loader2 className="mt-0.5 h-4 w-4 shrink-0 animate-spin text-[var(--color-accent)]" />
                  ) : (
                    <Circle className="mt-0.5 h-4 w-4 shrink-0 text-[var(--color-muted)]/60" />
                  )}
                  <span
                    className={`min-w-0 flex-1 leading-snug break-words ${
                      step.status === 'pending'
                        ? 'text-[var(--color-muted)]'
                        : 'text-[var(--color-ink)]'
                    }`}
                  >
                    {t(step.labelKey)}
                  </span>
                </div>
              ))}
            </div>
          </div>
        )}

        {error && (
          <div className="mt-4">
            <ChatErrorBanner message={error} onRetry={() => void runAgent(activeQuery)} />
          </div>
        )}

        {/* Synthesized Agent Report & Citations */}
        {result && (
          <div className="mt-5 space-y-5 animate-chat-appear">
            <section className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-5 shadow-[0_2px_10px_rgba(15,23,42,0.04)]">
              <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[var(--color-line)]/70 pb-3">
                <div className="flex min-w-0 items-center gap-2.5">
                  <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-xl bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
                    <AiAssistantIcon className="h-5 w-5" />
                  </div>
                  <div className="min-w-0">
                    <h2 className="text-sm sm:text-base font-semibold text-[var(--color-ink)]">
                      {t('agent_briefing_heading')}
                    </h2>
                    <div className="flex flex-wrap items-center gap-x-2 text-xs text-[var(--color-muted)] tabular-nums">
                      <span>{t('agent_articles_count', { count: result.articles.length })}</span>
                      <span aria-hidden="true">·</span>
                      <span>{t('agent_sources_count', { count: distinctSources.length })}</span>
                    </div>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={continueInChat}
                  className="inline-flex h-9 shrink-0 items-center gap-1.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-field)]/70 px-3 text-xs sm:text-sm font-medium text-[var(--color-badge)] transition-colors hover:bg-[var(--color-field)] cursor-pointer"
                >
                  <MessageSquarePlus className="h-4 w-4" />
                  <span>{t('agent_continue_chat')}</span>
                </button>
              </div>

              <p className="mt-3.5 text-sm sm:text-[15px] leading-relaxed text-[var(--color-ink)] break-words [overflow-wrap:anywhere]">
                {result.mode === 'trends'
                  ? t('agent_summary_trends', {
                      articles: result.articles.length,
                      sources: distinctSources.length,
                      trending: result.trendingOverlapCount,
                    })
                  : t('agent_summary_found', {
                      articles: result.articles.length,
                      sources: distinctSources.length,
                      query: result.query,
                    })}
              </p>

              {distinctSources.length > 0 && (
                <div className="mt-3 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-[var(--color-muted)]">
                  <Globe className="h-3.5 w-3.5 shrink-0 text-[var(--color-badge)]" />
                  <span className="font-medium text-[var(--color-ink)] break-words tabular-nums">
                    {result.mode === 'verify'
                      ? sourceCounts.map(([name, count]) => `${name} (${count})`).join(' · ')
                      : distinctSources.join(' · ')}
                  </span>
                </div>
              )}

              {result.articles.length > 0 ? (
                <div className="mt-4 border-t border-[var(--color-line)]/60 pt-3.5">
                  <h3 className="text-xs font-semibold text-[var(--color-muted)]">
                    {t('agent_key_highlights')}
                  </h3>
                  <ul className="mt-2.5 space-y-2">
                    {result.articles.slice(0, 4).map((item, idx) => (
                      <li
                        key={`${item.id ?? item.url ?? 'hl'}-${idx}`}
                        className="flex items-start gap-2 text-sm leading-snug text-[var(--color-ink)]"
                      >
                        <span className="mt-0.5 text-xs font-semibold text-[var(--color-badge)] tabular-nums">
                          {String(idx + 1).padStart(2, '0')}.
                        </span>
                        <span className="min-w-0 flex-1 break-words [overflow-wrap:anywhere]">
                          {item.title || item.summary || ''}
                          {item.source && (
                            <span className="ml-1.5 text-xs text-[var(--color-muted)]">
                              ({item.source})
                            </span>
                          )}
                        </span>
                      </li>
                    ))}
                  </ul>
                </div>
              ) : (
                <p className="mt-3 text-sm text-[var(--color-muted)]">
                  {t('agent_no_articles_note')}
                </p>
              )}
            </section>

            {result.articles.length > 0 && (
              <section>
                <div className="mb-2.5 flex items-center justify-between gap-2">
                  <h2 className="text-base sm:text-lg font-semibold text-[var(--color-ink)]">
                    {t('agent_sources_heading')}
                  </h2>
                  <span className="text-xs text-[var(--color-muted)] tabular-nums">
                    {t('agent_articles_count', { count: result.articles.length })}
                  </span>
                </div>
                <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] px-1 sm:px-2 py-1 divide-y divide-[var(--color-line)]/60 shadow-[0_2px_10px_rgba(15,23,42,0.04)]">
                  {result.articles.map((article, idx) => (
                    <div
                      key={`${article.id ?? article.url ?? 'agent-art'}-${idx}`}
                      className="py-1"
                    >
                      <ResultTile
                        article={article}
                        streamText
                        streamDelayMs={80 * Math.min(idx, 6)}
                        searchQuery={result.query}
                      />
                    </div>
                  ))}
                </div>
              </section>
            )}
          </div>
        )}
          </>
        )}
      </div>
    </div>
  );
}
