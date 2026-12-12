import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  Check,
  Copy,
  Download,
  Loader2,
  Pause,
  Play,
  RefreshCw,
  RotateCcw,
  Share2,
  ShieldCheck,
  Trash2,
  Volume2,
  VolumeX,
} from 'lucide-react';
import aiVoiceAcousticImg from '../assets/images/ai_voice_acoustic_1797057205647.jpg';
import { useApp } from '../context/AppContext';
import { ForFunVoiceIcon } from '../components/SidebarIcons';
import {
  KHMER_VOICE_PRESETS,
  MAX_KHMER_TTS_CHARS,
  MAX_VOICE_SECONDS,
  buildVoiceDownloadFilename,
  buildVoiceSocialShareUrl,
  clampKhmerTtsText,
  computeWaveformBars,
  countUnicodeChars,
  estimateVoiceDurationSeconds,
  formatAudioTime,
  getAudioExtensionFromMime,
  validateKhmerTtsInput,
  type KhmerVoiceGender,
  type VoiceSharePlatform,
} from '../utils/khmerTtsUtils';

interface GeneratedVoiceClip {
  blob: Blob;
  objectUrl: string;
  mimeType: string;
  sourceText: string;
  voice: KhmerVoiceGender;
  waveform: number[];
  sizeBytes: number;
}

interface TtsApiErrorBody {
  code?: string;
  detail?: string;
  estimatedTime?: number;
}

const PLAYBACK_RATES = [0.75, 1, 1.25, 1.5] as const;
const WAVEFORM_BAR_COUNT = 52;
const IDLE_WAVEFORM_BARS = Array.from({ length: WAVEFORM_BAR_COUNT }, (_, idx) => {
  const phase = (idx / (WAVEFORM_BAR_COUNT - 1)) * Math.PI;
  const wave = Math.sin(phase) * (0.45 + 0.32 * Math.sin(idx * 0.72));
  return Number(Math.max(0.14, Math.min(0.86, 0.16 + Math.abs(wave))).toFixed(2));
});

function formatFileSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  const kb = bytes / 1024;
  if (kb < 1024) return `${kb.toFixed(1)} KB`;
  return `${(kb / 1024).toFixed(2)} MB`;
}

async function decodeWaveformFromBlob(blob: Blob): Promise<number[]> {
  if (typeof window === 'undefined') return IDLE_WAVEFORM_BARS;
  const AudioCtx =
    window.AudioContext ||
    (window as unknown as { webkitAudioContext?: typeof AudioContext })
      .webkitAudioContext;
  if (!AudioCtx) return IDLE_WAVEFORM_BARS;

  let ctx: AudioContext | null = null;
  try {
    const buffer = await blob.arrayBuffer();
    ctx = new AudioCtx();
    const decoded = await ctx.decodeAudioData(buffer.slice(0));
    const channelData = decoded.getChannelData(0);
    return computeWaveformBars(channelData, WAVEFORM_BAR_COUNT);
  } catch {
    return IDLE_WAVEFORM_BARS;
  } finally {
    if (ctx) {
      void ctx.close().catch(() => {});
    }
  }
}

function TelegramIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-4 w-4 shrink-0" fill="currentColor" aria-hidden="true">
      <path d="M20.665 3.717 2.935 10.554c-1.21.486-1.203 1.161-.222 1.462l4.552 1.42 10.532-6.645c.498-.303.953-.14.579.192l-8.533 7.701-.314 4.692c.46 0 .663-.211.921-.46l2.211-2.15 4.599 3.397c.848.467 1.457.227 1.668-.785l3.019-14.228c.309-1.239-.473-1.8-1.282-1.434Z" />
    </svg>
  );
}

function FacebookIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-4 w-4 shrink-0" fill="currentColor" aria-hidden="true">
      <path d="M13.5 21v-8.2h2.76l.41-3.2H13.5V7.56c0-.93.26-1.56 1.59-1.56h1.7V3.14A22.8 22.8 0 0 0 14.32 3c-2.45 0-4.12 1.5-4.12 4.24V9.6H7.44v3.2h2.76V21h3.3Z" />
    </svg>
  );
}

function XIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-4 w-4 shrink-0" fill="currentColor" aria-hidden="true">
      <path d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231 5.45-6.231Zm-1.161 17.52h1.833L7.084 4.126H5.117L17.083 19.77Z" />
    </svg>
  );
}

function LinkedInIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-4 w-4 shrink-0" fill="currentColor" aria-hidden="true">
      <path d="M6.94 8.5H3.56V19.5h3.38V8.5ZM5.25 3.5a1.97 1.97 0 1 0 0 3.94 1.97 1.97 0 0 0 0-3.94ZM20.44 13.02c0-3.03-1.62-4.44-3.78-4.44-1.74 0-2.52.96-2.96 1.63V8.5h-3.38c.04.95 0 11 0 11h3.38v-6.14c0-.33.02-.66.12-.9.26-.65.86-1.33 1.87-1.33 1.32 0 1.85 1 1.85 2.47V19.5h3.38v-6.48h-.48Z" />
    </svg>
  );
}

export function ForFunPage() {
  const { t, showToast } = useApp();

  const [text, setText] = useState('');
  const [voice, setVoice] = useState<KhmerVoiceGender>('woman');
  const [trimmedNotice, setTrimmedNotice] = useState(false);
  const [generating, setGenerating] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [canRetry, setCanRetry] = useState(false);

  const [clip, setClip] = useState<GeneratedVoiceClip | null>(null);
  const [isPlaying, setIsPlaying] = useState(false);
  const [currentTime, setCurrentTime] = useState(0);
  const [duration, setDuration] = useState(0);
  const [playbackRate, setPlaybackRate] = useState<(typeof PLAYBACK_RATES)[number]>(1);
  const [isMuted, setIsMuted] = useState(false);
  const [copiedLink, setCopiedLink] = useState(false);
  const [acousticBgFailed, setAcousticBgFailed] = useState(false);

  const audioRef = useRef<HTMLAudioElement | null>(null);
  const activeObjectUrlRef = useRef<string | null>(null);
  const abortControllerRef = useRef<AbortController | null>(null);
  const textareaRef = useRef<HTMLTextAreaElement | null>(null);

  const charCount = useMemo(() => countUnicodeChars(text), [text]);
  const estimatedSeconds = useMemo(
    () => estimateVoiceDurationSeconds(text),
    [text],
  );
  const capacityPercent = Math.min(
    100,
    Math.round((charCount / MAX_KHMER_TTS_CHARS) * 100),
  );
  const isAtLimit = charCount >= MAX_KHMER_TTS_CHARS;
  const isNearLimit = charCount >= Math.floor(MAX_KHMER_TTS_CHARS * 0.85);

  const revokeCurrentAudio = useCallback(() => {
    const audio = audioRef.current;
    if (audio) {
      audio.pause();
      audio.currentTime = 0;
    }
    if (activeObjectUrlRef.current) {
      URL.revokeObjectURL(activeObjectUrlRef.current);
      activeObjectUrlRef.current = null;
    }
  }, []);

  useEffect(() => {
    return () => {
      abortControllerRef.current?.abort();
      revokeCurrentAudio();
    };
  }, [revokeCurrentAudio]);

  useEffect(() => {
    const audio = audioRef.current;
    if (!audio) return;
    audio.playbackRate = playbackRate;
  }, [playbackRate, clip?.objectUrl]);

  useEffect(() => {
    const audio = audioRef.current;
    if (!audio) return;
    audio.muted = isMuted;
  }, [isMuted, clip?.objectUrl]);

  const handleTextChange = (nextRaw: string) => {
    const rawLength = countUnicodeChars(nextRaw);
    if (rawLength > MAX_KHMER_TTS_CHARS) {
      setText(clampKhmerTtsText(nextRaw, MAX_KHMER_TTS_CHARS));
      setTrimmedNotice(true);
    } else {
      setText(nextRaw);
      if (trimmedNotice) setTrimmedNotice(false);
    }
    if (errorMessage) {
      setErrorMessage(null);
      setCanRetry(false);
    }
  };

  const applyPreset = (presetText: string) => {
    setText(clampKhmerTtsText(presetText, MAX_KHMER_TTS_CHARS));
    setTrimmedNotice(false);
    setErrorMessage(null);
    setCanRetry(false);
    textareaRef.current?.focus();
  };

  const handleClearText = () => {
    setText('');
    setTrimmedNotice(false);
    setErrorMessage(null);
    setCanRetry(false);
    textareaRef.current?.focus();
  };

  const handleDiscardClip = () => {
    revokeCurrentAudio();
    setClip(null);
    setIsPlaying(false);
    setCurrentTime(0);
    setDuration(0);
    showToast(t('fun_clip_discarded_toast'));
  };

  const handleGenerate = useCallback(async () => {
    const validation = validateKhmerTtsInput(text);
    if (!validation.valid) {
      const msgKey = validation.errorKey ?? 'fun_error_generic';
      setErrorMessage(t(msgKey, { max: MAX_KHMER_TTS_CHARS }));
      setCanRetry(false);
      return;
    }

    abortControllerRef.current?.abort();
    const controller = new AbortController();
    abortControllerRef.current = controller;

    setGenerating(true);
    setErrorMessage(null);
    setCanRetry(false);

    try {
      const response = await fetch('/api/khmer-tts', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Accept: 'audio/*, application/json',
        },
        body: JSON.stringify({ text: text.trim(), voice }),
        cache: 'no-store',
        signal: controller.signal,
      });

      const contentType = (response.headers.get('content-type') || '').toLowerCase();

      if (!response.ok) {
        let errorPayload: TtsApiErrorBody = {};
        if (contentType.includes('application/json')) {
          try {
            errorPayload = (await response.json()) as TtsApiErrorBody;
          } catch {
            errorPayload = {};
          }
        }

        if (errorPayload.code === 'SERVICE_WAKING_UP') {
          setErrorMessage(t('fun_error_model_loading'));
          setCanRetry(true);
        } else if (
          errorPayload.code === 'fun_error_empty' ||
          errorPayload.code === 'fun_error_too_long' ||
          errorPayload.code === 'fun_error_khmer_required'
        ) {
          setErrorMessage(t(errorPayload.code, { max: MAX_KHMER_TTS_CHARS }));
          setCanRetry(false);
        } else {
          setErrorMessage(errorPayload.detail || t('fun_error_generic'));
          setCanRetry(response.status >= 500 || response.status === 429);
        }
        return;
      }

      const blob = await response.blob();
      if (!blob || blob.size === 0) {
        setErrorMessage(t('fun_error_generic'));
        setCanRetry(true);
        return;
      }

      const mimeType =
        (blob.type && blob.type.startsWith('audio/') ? blob.type : contentType.split(';')[0]) ||
        'audio/wav';
      const waveform = await decodeWaveformFromBlob(blob);

      if (controller.signal.aborted) return;

      revokeCurrentAudio();
      const objectUrl = URL.createObjectURL(blob);
      activeObjectUrlRef.current = objectUrl;

      setClip({
        blob,
        objectUrl,
        mimeType,
        sourceText: text.trim(),
        voice,
        waveform,
        sizeBytes: blob.size,
      });
      setIsPlaying(false);
      setCurrentTime(0);
      setDuration(0);
      showToast(t('fun_clip_ready_toast'));
    } catch (err) {
      if ((err as { name?: string })?.name === 'AbortError') return;
      setErrorMessage(t('fun_error_generic'));
      setCanRetry(true);
    } finally {
      if (abortControllerRef.current === controller) {
        setGenerating(false);
      }
    }
  }, [revokeCurrentAudio, showToast, t, text, voice]);

  const togglePlayPause = async () => {
    const audio = audioRef.current;
    if (!audio || !clip) return;
    if (isPlaying) {
      audio.pause();
      setIsPlaying(false);
      return;
    }
    try {
      if (audio.currentTime >= Math.min(duration || MAX_VOICE_SECONDS, MAX_VOICE_SECONDS)) {
        audio.currentTime = 0;
        setCurrentTime(0);
      }
      await audio.play();
      setIsPlaying(true);
    } catch {
      setIsPlaying(false);
    }
  };

  const handleReplay = async () => {
    const audio = audioRef.current;
    if (!audio || !clip) return;
    audio.currentTime = 0;
    setCurrentTime(0);
    try {
      await audio.play();
      setIsPlaying(true);
    } catch {
      setIsPlaying(false);
    }
  };

  const seekToRatio = (ratio: number) => {
    const audio = audioRef.current;
    if (!audio || !clip) return;
    const effectiveDuration = Math.min(
      duration || estimatedSeconds || MAX_VOICE_SECONDS,
      MAX_VOICE_SECONDS,
    );
    if (effectiveDuration <= 0) return;
    const clampedRatio = Math.max(0, Math.min(1, ratio));
    const target = clampedRatio * effectiveDuration;
    audio.currentTime = target;
    setCurrentTime(target);
  };

  const handleWaveformClick = (e: React.MouseEvent<HTMLDivElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    if (rect.width <= 0) return;
    seekToRatio((e.clientX - rect.left) / rect.width);
  };

  const handleWaveformKeyDown = (e: React.KeyboardEvent<HTMLDivElement>) => {
    const effectiveDuration = Math.min(duration || MAX_VOICE_SECONDS, MAX_VOICE_SECONDS);
    if (effectiveDuration <= 0) return;
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      seekToRatio((currentTime + 2) / effectiveDuration);
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault();
      seekToRatio((currentTime - 2) / effectiveDuration);
    } else if (e.key === 'Home') {
      e.preventDefault();
      seekToRatio(0);
    } else if (e.key === 'End') {
      e.preventDefault();
      seekToRatio(1);
    }
  };

  const handleDownload = () => {
    if (!clip) return;
    const filename = buildVoiceDownloadFilename(clip.mimeType);
    const link = document.createElement('a');
    link.href = clip.objectUrl;
    link.download = filename;
    document.body.appendChild(link);
    link.click();
    link.remove();
    showToast(t('fun_downloaded_toast'));
  };

  const sharePageUrl = useMemo(() => {
    if (typeof window === 'undefined') return 'https://www.releasetoday.online/for-fun';
    return `${window.location.origin}/for-fun`;
  }, []);

  const handleCopyLink = async () => {
    try {
      await navigator.clipboard.writeText(sharePageUrl);
      setCopiedLink(true);
      showToast(t('link_copied'));
      window.setTimeout(() => setCopiedLink(false), 1800);
    } catch {
      showToast(t('failed_to_copy_link'));
    }
  };

  const handleNativeShareAudio = async () => {
    if (!clip) return;
    const filename = buildVoiceDownloadFilename(clip.mimeType);
    const file = new File([clip.blob], filename, { type: clip.mimeType });
    const nav = navigator as Navigator & {
      canShare?: (data: ShareData) => boolean;
    };

    try {
      if (typeof nav.share === 'function' && nav.canShare?.({ files: [file] })) {
        await nav.share({
          title: t('fun_title'),
          text: clip.sourceText,
          files: [file],
        });
        return;
      }
      if (typeof nav.share === 'function') {
        await nav.share({
          title: t('fun_title'),
          text: clip.sourceText,
          url: sharePageUrl,
        });
        return;
      }
    } catch (err) {
      if ((err as { name?: string })?.name === 'AbortError') {
        return;
      }
    }

    try {
      await navigator.clipboard.writeText(sharePageUrl);
      showToast(t('fun_share_fallback_toast'));
    } catch {
      showToast(t('failed_to_copy_link'));
    }
  };

  const socialPlatforms: Array<{
    id: VoiceSharePlatform;
    label: string;
    icon: React.ReactNode;
  }> = [
    { id: 'telegram', label: 'Telegram', icon: <TelegramIcon /> },
    { id: 'facebook', label: 'Facebook', icon: <FacebookIcon /> },
    { id: 'x', label: 'X', icon: <XIcon /> },
    { id: 'linkedin', label: 'LinkedIn', icon: <LinkedInIcon /> },
  ];

  const effectiveDuration = Math.min(
    duration > 0 ? duration : estimatedSeconds || 0,
    MAX_VOICE_SECONDS,
  );
  const progressRatio =
    effectiveDuration > 0 ? Math.min(1, currentTime / effectiveDuration) : 0;
  const formatExtLabel = clip
    ? getAudioExtensionFromMime(clip.mimeType).toUpperCase()
    : '';

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto flex w-full max-w-3xl flex-col gap-6 px-4 py-6 sm:px-6 sm:py-8">
        {/* Obsidian AI Acoustic Studio Header */}
        <header className="relative overflow-hidden rounded-2xl border border-[#24304D] bg-[#070B18] p-5 sm:p-6 text-white shadow-[0_12px_32px_-12px_rgba(15,23,42,0.42)]">
          {!acousticBgFailed && (
            <img
              src={aiVoiceAcousticImg}
              alt=""
              aria-hidden="true"
              referrerPolicy="no-referrer"
              onError={() => setAcousticBgFailed(true)}
              className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-60"
            />
          )}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute inset-0"
            style={{
              background:
                'linear-gradient(125deg, rgba(7,11,24,0.9) 0%, rgba(15,23,42,0.58) 55%, rgba(7,11,24,0.92) 100%)',
            }}
          />

          <div className="relative z-10 space-y-2.5">
            <div className="flex items-center gap-3.5">
              <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl border border-white/15 bg-[#0F172A]/85 text-[#A5B4FC]">
                <ForFunVoiceIcon active className="h-5 w-5" />
              </div>
              <div className="min-w-0">
                <h1 className="text-xl font-bold tracking-tight text-white sm:text-2xl">
                  {t('fun_title')}
                </h1>
                <p className="mt-0.5 text-xs font-medium text-[#A5B4FC]">
                  {t('fun_meta_line')}
                </p>
              </div>
            </div>
            <p className="max-w-2xl text-sm leading-relaxed text-slate-300">
              {t('fun_subtitle')}
            </p>
          </div>
        </header>

        {/* Khmer Text Composer Card */}
        <section
          aria-labelledby="khmer-tts-input-label"
          className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-5 shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
        >
          {/* Starter Presets */}
          <div className="mb-4">
            <div className="mb-2 text-xs font-semibold text-[var(--color-muted)]">
              {t('fun_presets_label')}
            </div>
            <div className="flex flex-wrap gap-2">
              {KHMER_VOICE_PRESETS.map((preset) => {
                const isSelected = text.trim() === preset.text.trim();
                return (
                  <button
                    key={preset.id}
                    type="button"
                    disabled={generating}
                    onClick={() => applyPreset(preset.text)}
                    className={`rounded-lg border px-3 py-1.5 text-xs font-medium transition-colors cursor-pointer disabled:opacity-50 ${
                      isSelected
                        ? 'border-[var(--color-accent)] bg-[var(--color-accent)] text-[var(--color-on-accent)]'
                        : 'border-[var(--color-line)] bg-[var(--color-field)] text-[var(--color-ink)] hover:border-[var(--color-ink)]/30 hover:bg-[var(--color-ink)]/[0.06]'
                    }`}
                  >
                    {t(preset.labelKey)}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Khmer Textarea */}
          <div className="space-y-2">
            <div className="flex flex-wrap items-baseline justify-between gap-2">
              <label
                id="khmer-tts-input-label"
                htmlFor="khmer-tts-input"
                className="text-sm font-semibold text-[var(--color-ink)]"
              >
                {t('fun_input_label')}
              </label>
              <div className="flex items-center gap-3 text-xs tabular-nums">
                <span
                  className={
                    isAtLimit
                      ? 'font-semibold text-[var(--color-danger)]'
                      : isNearLimit
                        ? 'font-semibold text-amber-600 dark:text-amber-400'
                        : 'text-[var(--color-muted)]'
                  }
                >
                  {t('fun_chars_counter', {
                    count: charCount,
                    max: MAX_KHMER_TTS_CHARS,
                  })}
                </span>
                <span className="text-[var(--color-line)]" aria-hidden="true">
                  ·
                </span>
                <span className="font-medium text-[var(--color-ink)]">
                  {t('fun_duration_estimate', {
                    seconds: estimatedSeconds,
                    max: MAX_VOICE_SECONDS,
                  })}
                </span>
              </div>
            </div>

            <textarea
              ref={textareaRef}
              id="khmer-tts-input"
              rows={4}
              value={text}
              onChange={(e) => handleTextChange(e.target.value)}
              onKeyDown={(e) => {
                if ((e.metaKey || e.ctrlKey) && e.key === 'Enter' && !generating) {
                  e.preventDefault();
                  void handleGenerate();
                }
              }}
              placeholder={t('fun_input_placeholder')}
              aria-describedby="khmer-tts-capacity-note"
              disabled={generating}
              className="w-full resize-y rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] px-4 py-3 text-[15px] leading-[1.8] text-[var(--color-ink)] placeholder:text-[var(--color-muted)]/75 focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-60"
            />

            {/* 40s Capacity Progress Track */}
            <div className="space-y-1.5">
              <div
                className="h-1.5 w-full overflow-hidden rounded-full bg-[var(--color-field)]"
                role="progressbar"
                aria-label={t('fun_duration_estimate', {
                  seconds: estimatedSeconds,
                  max: MAX_VOICE_SECONDS,
                })}
                aria-valuemin={0}
                aria-valuemax={MAX_KHMER_TTS_CHARS}
                aria-valuenow={charCount}
              >
                <div
                  className={`h-full rounded-full transition-[width,background-color] duration-150 ${
                    isAtLimit
                      ? 'bg-[var(--color-danger)]'
                      : isNearLimit
                        ? 'bg-amber-500'
                        : 'bg-[var(--color-accent)]'
                  }`}
                  style={{ width: `${capacityPercent}%` }}
                />
              </div>
              <div
                id="khmer-tts-capacity-note"
                className="flex flex-wrap items-center justify-between gap-2 text-xs text-[var(--color-muted)]"
              >
                <span className="inline-flex items-center gap-1.5">
                  <ShieldCheck className="h-3.5 w-3.5 shrink-0" />
                  {trimmedNotice
                    ? t('fun_trimmed_notice', { max: MAX_KHMER_TTS_CHARS })
                    : isAtLimit
                      ? t('fun_limit_reached', { max: MAX_KHMER_TTS_CHARS })
                      : t('fun_no_history_note')}
                </span>
                <span className="hidden sm:inline">{t('fun_shortcut_hint')}</span>
              </div>
            </div>
          </div>

          {/* Inline Error Banner */}
          {errorMessage && (
            <div
              role="alert"
              className="mt-4 flex items-start justify-between gap-3 rounded-xl border border-[var(--color-danger)]/35 bg-[var(--color-danger)]/[0.06] px-3.5 py-3 text-sm text-[var(--color-danger)]"
            >
              <div className="flex min-w-0 items-start gap-2.5">
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
                <p className="leading-relaxed">{errorMessage}</p>
              </div>
              {canRetry && (
                <button
                  type="button"
                  onClick={() => void handleGenerate()}
                  disabled={generating}
                  className="inline-flex shrink-0 items-center gap-1 rounded-lg border border-[var(--color-danger)]/40 px-2.5 py-1 text-xs font-semibold hover:bg-[var(--color-danger)]/10 cursor-pointer"
                >
                  <RefreshCw className="h-3.5 w-3.5" />
                  {t('retry')}
                </button>
              )}
            </div>
          )}

          {/* Composer Voice Selector & Actions */}
          <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-2.5">
              <span className="text-xs font-semibold text-[var(--color-muted)]">
                {t('fun_voice_label')}
              </span>
              <div
                role="radiogroup"
                aria-label={t('fun_voice_label')}
                className="inline-flex items-center rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] p-1"
              >
                {(
                  [
                    { id: 'woman' as const, label: t('fun_voice_woman') },
                    { id: 'man' as const, label: t('fun_voice_man') },
                  ] as const
                ).map((opt) => {
                  const selected = voice === opt.id;
                  return (
                    <button
                      key={opt.id}
                      type="button"
                      role="radio"
                      aria-checked={selected}
                      disabled={generating}
                      onClick={() => setVoice(opt.id)}
                      className={`rounded-lg px-3.5 py-1.5 text-xs font-semibold transition-colors cursor-pointer disabled:opacity-50 ${
                        selected
                          ? 'bg-[var(--color-accent)] text-[var(--color-on-accent)]'
                          : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                      }`}
                    >
                      {opt.label}
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="flex flex-wrap items-center justify-end gap-2.5">
              {text.length > 0 && (
                <button
                  type="button"
                  onClick={handleClearText}
                  disabled={generating}
                  className="rounded-xl border border-[var(--color-line)] px-4 py-2.5 text-sm font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
                >
                  {t('fun_clear_btn')}
                </button>
              )}
              <button
                type="button"
                onClick={() => void handleGenerate()}
                disabled={generating || charCount === 0}
                className="inline-flex items-center justify-center gap-2 rounded-xl bg-[var(--color-accent)] px-5 py-2.5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 active:scale-[0.98] cursor-pointer disabled:cursor-not-allowed disabled:opacity-45"
              >
                {generating ? (
                  <>
                    <Loader2 className="h-4 w-4 animate-spin" />
                    <span>{t('fun_generating_btn')}</span>
                  </>
                ) : (
                  <>
                    <Volume2 className="h-4 w-4" />
                    <span>{t('fun_generate_btn')}</span>
                  </>
                )}
              </button>
            </div>
          </div>
        </section>

        {/* Interactive Voice Studio Player */}
        <section
          aria-label={t('fun_player_title')}
          className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-5 shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
        >
          {!clip ? (
            <div className="flex flex-col items-center justify-center py-6 text-center">
              <div
                aria-hidden="true"
                className="mb-4 flex h-12 w-full max-w-md items-center justify-center gap-[3px] px-2"
              >
                {IDLE_WAVEFORM_BARS.slice(0, 36).map((height, idx) => (
                  <span
                    key={idx}
                    className={`w-1 rounded-full transition-all duration-300 ${
                      generating
                        ? 'animate-pulse bg-[var(--color-accent)]/60'
                        : 'bg-[var(--color-line)]'
                    }`}
                    style={{ height: `${Math.round(height * 40)}px` }}
                  />
                ))}
              </div>
              <h2 className="text-base font-semibold text-[var(--color-ink)]">
                {generating ? t('fun_generating_btn') : t('fun_player_empty_title')}
              </h2>
              <p className="mt-1.5 max-w-md text-sm leading-relaxed text-[var(--color-muted)]">
                {t('fun_player_empty_desc')}
              </p>
            </div>
          ) : (
            <div className="space-y-5">
              {/* Hidden native audio element wired to state */}
              <audio
                ref={audioRef}
                src={clip.objectUrl}
                preload="metadata"
                onLoadedMetadata={(e) => {
                  const mediaDuration = e.currentTarget.duration;
                  if (Number.isFinite(mediaDuration) && mediaDuration > 0) {
                    setDuration(Math.min(mediaDuration, MAX_VOICE_SECONDS));
                  }
                }}
                onTimeUpdate={(e) => {
                  const media = e.currentTarget;
                  if (media.currentTime >= MAX_VOICE_SECONDS) {
                    media.pause();
                    media.currentTime = MAX_VOICE_SECONDS;
                    setCurrentTime(MAX_VOICE_SECONDS);
                    setIsPlaying(false);
                    return;
                  }
                  setCurrentTime(media.currentTime);
                }}
                onEnded={() => {
                  setIsPlaying(false);
                  setCurrentTime(effectiveDuration);
                }}
                onPause={() => setIsPlaying(false)}
                onPlay={() => setIsPlaying(true)}
              />

              {/* Clip Header */}
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <h2 className="text-base font-semibold text-[var(--color-ink)]">
                    {t('fun_player_title')}
                  </h2>
                  <p className="mt-0.5 text-xs tabular-nums text-[var(--color-muted)]">
                    {clip.voice === 'man' ? t('fun_voice_man') : t('fun_voice_woman')} ·{' '}
                    {formatAudioTime(effectiveDuration)} · {formatExtLabel} ·{' '}
                    {formatFileSize(clip.sizeBytes)}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={handleDiscardClip}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--color-line)] px-3 py-1.5 text-xs font-medium text-[var(--color-muted)] transition-colors hover:border-[var(--color-danger)]/40 hover:text-[var(--color-danger)] cursor-pointer"
                >
                  <Trash2 className="h-3.5 w-3.5" />
                  <span>{t('fun_discard_clip')}</span>
                </button>
              </div>

              {/* Interactive Decoded Waveform Scrubber */}
              <div className="rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] px-3.5 py-4">
                <div
                  role="slider"
                  tabIndex={0}
                  aria-label={t('fun_player_title')}
                  aria-valuemin={0}
                  aria-valuemax={Math.max(1, Math.round(effectiveDuration))}
                  aria-valuenow={Math.round(currentTime)}
                  aria-valuetext={`${formatAudioTime(currentTime)} / ${formatAudioTime(effectiveDuration)}`}
                  onClick={handleWaveformClick}
                  onKeyDown={handleWaveformKeyDown}
                  className="flex h-16 w-full cursor-pointer items-center gap-[3px] select-none focus:outline-none focus-visible:ring-2 focus-visible:ring-[var(--color-accent)] rounded-md"
                >
                  {clip.waveform.map((amplitude, idx) => {
                    const barPosition = (idx + 0.5) / clip.waveform.length;
                    const isActiveBar = barPosition <= progressRatio;
                    const heightPx = Math.max(8, Math.round(amplitude * 56));
                    return (
                      <span
                        key={idx}
                        className={`flex-1 rounded-full transition-colors duration-100 ${
                          isActiveBar
                            ? 'bg-[var(--color-accent)]'
                            : 'bg-[var(--color-ink)]/18 hover:bg-[var(--color-ink)]/30'
                        }`}
                        style={{ height: `${heightPx}px` }}
                      />
                    );
                  })}
                </div>

                <div className="mt-2.5 flex items-center justify-between text-xs font-medium tabular-nums text-[var(--color-muted)]">
                  <span>{formatAudioTime(currentTime)}</span>
                  <span>{formatAudioTime(effectiveDuration)}</span>
                </div>
              </div>

              {/* Playback Transport Bar */}
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div className="flex items-center gap-2">
                  <button
                    type="button"
                    onClick={() => void togglePlayPause()}
                    aria-label={isPlaying ? t('fun_pause') : t('fun_play')}
                    className="inline-flex h-11 w-11 items-center justify-center rounded-full bg-[var(--color-accent)] text-[var(--color-on-accent)] transition-transform hover:opacity-90 active:scale-95 cursor-pointer"
                  >
                    {isPlaying ? (
                      <Pause className="h-5 w-5" />
                    ) : (
                      <Play className="h-5 w-5 translate-x-[1px]" />
                    )}
                  </button>

                  <button
                    type="button"
                    onClick={() => void handleReplay()}
                    aria-label={t('fun_replay')}
                    title={t('fun_replay')}
                    className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-[var(--color-line)] text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer"
                  >
                    <RotateCcw className="h-4 w-4" />
                  </button>

                  <button
                    type="button"
                    onClick={() => setIsMuted((prev) => !prev)}
                    aria-label={isMuted ? t('fun_unmute') : t('fun_mute')}
                    title={isMuted ? t('fun_unmute') : t('fun_mute')}
                    className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-[var(--color-line)] text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer"
                  >
                    {isMuted ? (
                      <VolumeX className="h-4 w-4 text-[var(--color-muted)]" />
                    ) : (
                      <Volume2 className="h-4 w-4" />
                    )}
                  </button>
                </div>

                {/* Playback Speed Controls */}
                <div
                  className="inline-flex items-center rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] p-1"
                  role="group"
                  aria-label={t('fun_speed')}
                >
                  {PLAYBACK_RATES.map((rate) => {
                    const active = playbackRate === rate;
                    return (
                      <button
                        key={rate}
                        type="button"
                        onClick={() => setPlaybackRate(rate)}
                        className={`rounded-lg px-2.5 py-1 text-xs font-semibold tabular-nums transition-colors cursor-pointer ${
                          active
                            ? 'bg-[var(--color-accent)] text-[var(--color-on-accent)]'
                            : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                        }`}
                      >
                        {rate}×
                      </button>
                    );
                  })}
                </div>
              </div>

              {/* Download & Social Share Section */}
              <div className="space-y-3 border-t border-[var(--color-line)] pt-4">
                <div className="flex flex-wrap items-center gap-2.5">
                  <button
                    type="button"
                    onClick={handleDownload}
                    className="inline-flex flex-1 items-center justify-center gap-2 rounded-xl bg-[var(--color-accent)] px-4 py-2.5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 active:scale-[0.98] cursor-pointer sm:flex-none"
                  >
                    <Download className="h-4 w-4" />
                    <span>{t('fun_download')}</span>
                  </button>

                  <button
                    type="button"
                    onClick={() => void handleNativeShareAudio()}
                    className="inline-flex flex-1 items-center justify-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] px-4 py-2.5 text-sm font-semibold text-[var(--color-ink)] transition-colors hover:bg-[var(--color-ink)]/[0.06] active:scale-[0.98] cursor-pointer sm:flex-none"
                  >
                    <Share2 className="h-4 w-4" />
                    <span>{t('fun_share_audio')}</span>
                  </button>
                </div>

                <div className="space-y-2">
                  <div className="text-xs font-semibold text-[var(--color-muted)]">
                    {t('fun_share_social_label')}
                  </div>
                  <div className="flex flex-wrap items-center gap-2">
                    {socialPlatforms.map((item) => (
                      <a
                        key={item.id}
                        href={buildVoiceSocialShareUrl(
                          item.id,
                          sharePageUrl,
                          clip.sourceText,
                        )}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="inline-flex items-center gap-2 rounded-lg border border-[var(--color-line)] px-3 py-1.5 text-xs font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)]"
                      >
                        {item.icon}
                        <span>{item.label}</span>
                      </a>
                    ))}

                    <button
                      type="button"
                      onClick={() => void handleCopyLink()}
                      className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--color-line)] px-3 py-1.5 text-xs font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer"
                    >
                      {copiedLink ? (
                        <Check className="h-3.5 w-3.5 text-emerald-600 dark:text-emerald-400" />
                      ) : (
                        <Copy className="h-3.5 w-3.5" />
                      )}
                      <span>{t('fun_copy_link')}</span>
                    </button>
                  </div>
                  <p className="text-xs leading-relaxed text-[var(--color-muted)]">
                    {t('fun_share_hint')}
                  </p>
                </div>
              </div>
            </div>
          )}
        </section>
      </div>
    </div>
  );
}
