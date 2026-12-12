import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import {
  Check,
  Copy,
  Download,
  FileText,
  Loader2,
  Lock,
  Maximize2,
  Mic,
  Minimize2,
  Pause,
  Play,
  RotateCcw,
  Square,
  Trash2,
  Upload,
  FastForward,
  AlertCircle,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import {
  MeetingRecorderVisualizer,
  type VisualizerPhase,
} from '../components/MeetingRecorderVisualizer';
import {
  MicPermissionDialog,
  type MicPermissionDialogState,
} from '../components/MicPermissionDialog';
import {
  analyzeVoiceTune,
  buildMeetingSummaryFilename,
  buildMeetingTranscriptFilename,
  countTranscriptStats,
  createIdleVoiceTune,
  encodeMonoPcmToWav,
  extractSummaryText,
  extractTranscriptText,
  formatAudioSize,
  formatMeetingDuration,
  shouldAutoOpenMicPermissionDialog,
  tokenizeForStream,
  validateMeetingAudioFile,
  type VoiceTuneMetrics,
} from '../utils/meetingUtils';

const MIC_ALLOWED_STORAGE_KEY = 'meeting_mic_allowed';

function readRememberedMicAllowed(): boolean {
  try {
    return typeof window !== 'undefined' && window.localStorage.getItem(MIC_ALLOWED_STORAGE_KEY) === '1';
  } catch {
    return false;
  }
}

function writeRememberedMicAllowed(allowed: boolean): void {
  try {
    if (typeof window === 'undefined') return;
    if (allowed) {
      window.localStorage.setItem(MIC_ALLOWED_STORAGE_KEY, '1');
    } else {
      window.localStorage.removeItem(MIC_ALLOWED_STORAGE_KEY);
    }
  } catch {
    // Ignore storage errors in restricted browsing modes
  }
}

interface CapturedAudioClip {
  blob: Blob;
  filename: string;
  url: string;
  durationSec: number;
  sizeBytes: number;
}

function pickSupportedRecorderMimeType(): string {
  if (typeof MediaRecorder === 'undefined' || typeof MediaRecorder.isTypeSupported !== 'function') {
    return '';
  }
  const candidates = [
    'audio/webm;codecs=opus',
    'audio/webm',
    'audio/mp4',
    'audio/ogg;codecs=opus',
    'audio/ogg',
  ];
  for (const mime of candidates) {
    if (MediaRecorder.isTypeSupported(mime)) {
      return mime;
    }
  }
  return '';
}

function extensionFromMime(mimeType: string): string {
  const lower = mimeType.toLowerCase();
  if (lower.includes('wav')) return 'wav';
  if (lower.includes('mp4') || lower.includes('m4a')) return 'm4a';
  if (lower.includes('mpeg') || lower.includes('mp3')) return 'mp3';
  if (lower.includes('ogg')) return 'ogg';
  if (lower.includes('flac')) return 'flac';
  return 'webm';
}

async function convertBlobToCompactWav(blob: Blob): Promise<Blob | null> {
  if (typeof window === 'undefined') return null;
  const AudioCtx =
    window.AudioContext ||
    (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
  if (!AudioCtx) return null;

  let decodeCtx: AudioContext | null = null;
  try {
    const arrayBuffer = await blob.arrayBuffer();
    decodeCtx = new AudioCtx();
    const audioBuffer = await decodeCtx.decodeAudioData(arrayBuffer.slice(0));
    const channels = audioBuffer.numberOfChannels;
    const length = audioBuffer.length;
    if (length === 0) return null;

    // Mix down to mono Float32Array
    const mono = new Float32Array(length);
    for (let ch = 0; ch < channels; ch += 1) {
      const data = audioBuffer.getChannelData(ch);
      for (let i = 0; i < length; i += 1) {
        mono[i] += data[i] / channels;
      }
    }

    const wavBuffer = encodeMonoPcmToWav(mono, audioBuffer.sampleRate, 16000);
    return new Blob([wavBuffer], { type: 'audio/wav' });
  } catch {
    return null;
  } finally {
    if (decodeCtx) {
      void decodeCtx.close().catch(() => {});
    }
  }
}

export function MeetingPage() {
  const { user, openAuthDialog, t, showToast } = useApp();
  const isSignedIn = user !== null;

  const [phase, setPhase] = useState<VisualizerPhase>('idle');
  const [hasPendingRecording, setHasPendingRecording] = useState(false);
  const [elapsedSeconds, setElapsedSeconds] = useState(0);
  const [audioClip, setAudioClip] = useState<CapturedAudioClip | null>(null);
  const [isPlayingClip, setIsPlayingClip] = useState(false);
  const [fullTranscript, setFullTranscript] = useState('');
  const [displayedTranscript, setDisplayedTranscript] = useState('');
  const [summaryText, setSummaryText] = useState('');
  const [displayedSummary, setDisplayedSummary] = useState('');
  const [isSummarizing, setIsSummarizing] = useState(false);
  const [summaryError, setSummaryError] = useState<string | null>(null);
  const [summaryCopied, setSummaryCopied] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const meterBarRefs = useRef<(HTMLSpanElement | null)[]>([]);
  const [micDialogOpen, setMicDialogOpen] = useState(false);
  const [micPermissionGranted, setMicPermissionGranted] = useState<boolean>(() =>
    readRememberedMicAllowed(),
  );
  const [micDialogState, setMicDialogState] =
    useState<MicPermissionDialogState>('prompt');
  const [micRequesting, setMicRequesting] = useState(false);
  const [micDialogError, setMicDialogError] = useState<string | null>(null);
  const startAfterGrantRef = useRef<boolean>(false);

  // Refs for real-time 60fps canvas visualizer without triggering React renders
  const audioLevelRef = useRef<number>(0);
  const frequencyBinsRef = useRef<Float32Array>(new Float32Array(32));
  const voiceTuneRef = useRef<VoiceTuneMetrics>(createIdleVoiceTune());

  // Recording / Web Audio refs
  const mediaStreamRef = useRef<MediaStream | null>(null);
  const mediaRecorderRef = useRef<MediaRecorder | null>(null);
  const recordedChunksRef = useRef<Blob[]>([]);
  const recorderMimeRef = useRef<string>('');
  const audioContextRef = useRef<AudioContext | null>(null);
  const analyserRef = useRef<AnalyserNode | null>(null);
  const meterRafRef = useRef<number>(0);
  const lastMeterUiUpdateRef = useRef<number>(0);
  const timerIntervalRef = useRef<number | null>(null);
  const elapsedRef = useRef<number>(0);
  const discardOnStopRef = useRef<boolean>(false);

  // Upload, summary & streaming refs
  const uploadAbortRef = useRef<AbortController | null>(null);
  const summaryAbortRef = useRef<AbortController | null>(null);
  const streamTimerRef = useRef<number | null>(null);
  const summaryStreamTimerRef = useRef<number | null>(null);
  const streamTokensRef = useRef<string[]>([]);
  const streamIndexRef = useRef<number>(0);

  // DOM refs
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const audioPlayerRef = useRef<HTMLAudioElement | null>(null);
  const transcriptViewportRef = useRef<HTMLDivElement | null>(null);
  const userScrolledUpRef = useRef<boolean>(false);

  const stopStreamAnimation = useCallback(() => {
    if (streamTimerRef.current !== null) {
      window.clearTimeout(streamTimerRef.current);
      streamTimerRef.current = null;
    }
  }, []);

  const stopSummaryStreamAnimation = useCallback(() => {
    if (summaryStreamTimerRef.current !== null) {
      window.clearTimeout(summaryStreamTimerRef.current);
      summaryStreamTimerRef.current = null;
    }
  }, []);

  const stopTimer = useCallback(() => {
    if (timerIntervalRef.current !== null) {
      window.clearInterval(timerIntervalRef.current);
      timerIntervalRef.current = null;
    }
  }, []);

  const stopAudioMeterAndTracks = useCallback(() => {
    if (meterRafRef.current) {
      window.cancelAnimationFrame(meterRafRef.current);
      meterRafRef.current = 0;
    }
    audioLevelRef.current = 0;
    frequencyBinsRef.current.fill(0);
    voiceTuneRef.current = createIdleVoiceTune();
    for (let i = 0; i < meterBarRefs.current.length; i += 1) {
      const el = meterBarRefs.current[i];
      if (el) {
        el.style.transform = 'scaleY(0.14)';
        el.style.boxShadow = 'none';
        el.dataset.level = '14';
      }
    }

    if (audioContextRef.current) {
      void audioContextRef.current.close().catch(() => {});
      audioContextRef.current = null;
    }
    analyserRef.current = null;

    if (mediaStreamRef.current) {
      for (const track of mediaStreamRef.current.getTracks()) {
        track.stop();
      }
      mediaStreamRef.current = null;
    }
  }, []);

  const revokeClip = useCallback((clip: CapturedAudioClip | null) => {
    if (clip?.url) {
      URL.revokeObjectURL(clip.url);
    }
  }, []);

  // Cleanup everything on unmount
  useEffect(() => {
    return () => {
      stopStreamAnimation();
      stopSummaryStreamAnimation();
      stopTimer();
      stopAudioMeterAndTracks();
      uploadAbortRef.current?.abort();
      summaryAbortRef.current?.abort();
    };
  }, [stopStreamAnimation, stopSummaryStreamAnimation, stopTimer, stopAudioMeterAndTracks]);

  // Revoke object URL whenever audioClip changes or unmounts
  useEffect(() => {
    return () => {
      revokeClip(audioClip);
    };
  }, [audioClip, revokeClip]);

  // Allow Escape key to exit true full-screen visualizer mode
  useEffect(() => {
    if (!isFullscreen || micDialogOpen) return undefined;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        setIsFullscreen(false);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [isFullscreen, micDialogOpen]);

  // Check microphone permission on page load (signed-in users only) — never re-open once allowed
  useEffect(() => {
    if (!isSignedIn) {
      setMicDialogOpen(false);
      setIsFullscreen(false);
      stopStreamAnimation();
      stopSummaryStreamAnimation();
      stopTimer();
      stopAudioMeterAndTracks();
      uploadAbortRef.current?.abort();
      summaryAbortRef.current?.abort();
      return undefined;
    }

    let cancelled = false;
    let statusObj: PermissionStatus | null = null;

    const supported =
      typeof navigator !== 'undefined' &&
      Boolean(navigator.mediaDevices) &&
      typeof navigator.mediaDevices.getUserMedia === 'function' &&
      typeof MediaRecorder !== 'undefined';

    if (!supported) {
      setMicDialogState('unsupported');
      return undefined;
    }

    const detectLabeledAudioInput = async (): Promise<boolean> => {
      try {
        if (typeof navigator.mediaDevices.enumerateDevices !== 'function') {
          return false;
        }
        const devices = await navigator.mediaDevices.enumerateDevices();
        return devices.some(
          (device) => device.kind === 'audioinput' && Boolean(device.label?.trim()),
        );
      } catch {
        return false;
      }
    };

    const evaluatePermission = async (
      permissionState: 'granted' | 'denied' | 'prompt' | 'unknown',
    ) => {
      if (cancelled) return;
      const hasLabeledAudioInput =
        permissionState === 'granted' ? true : await detectLabeledAudioInput();
      if (cancelled) return;

      const previouslyAllowed = readRememberedMicAllowed();
      const shouldOpen = shouldAutoOpenMicPermissionDialog({
        permissionState,
        hasLabeledAudioInput,
        previouslyAllowed,
      });

      if (permissionState === 'denied') {
        writeRememberedMicAllowed(false);
        setMicPermissionGranted(false);
        setMicDialogState('denied');
        setMicDialogOpen(shouldOpen);
        return;
      }

      if (!shouldOpen) {
        if (permissionState === 'granted' || hasLabeledAudioInput) {
          writeRememberedMicAllowed(true);
        }
        setMicPermissionGranted(true);
        setMicDialogError(null);
        setMicDialogOpen(false);
        return;
      }

      setMicPermissionGranted(false);
      setMicDialogState('prompt');
      setMicDialogOpen(true);
    };

    if (navigator.permissions && typeof navigator.permissions.query === 'function') {
      navigator.permissions
        .query({ name: 'microphone' as PermissionName })
        .then((status) => {
          if (cancelled) return;
          statusObj = status;
          void evaluatePermission(status.state);
          status.onchange = () => {
            void evaluatePermission(status.state);
          };
        })
        .catch(() => {
          void evaluatePermission('unknown');
        });
    } else {
      void evaluatePermission('unknown');
    }

    return () => {
      cancelled = true;
      if (statusObj) {
        statusObj.onchange = null;
      }
    };
  }, [
    isSignedIn,
    stopAudioMeterAndTracks,
    stopStreamAnimation,
    stopSummaryStreamAnimation,
    stopTimer,
  ]);

  const startStreamingReveal = useCallback(
    (text: string) => {
      stopStreamAnimation();
      setIsFullscreen(false);
      setFullTranscript(text);

      if (!text.trim()) {
        setDisplayedTranscript('');
        setPhase('done');
        return;
      }

      const prefersReducedMotion =
        typeof window !== 'undefined' &&
        typeof window.matchMedia === 'function' &&
        window.matchMedia('(prefers-reduced-motion: reduce)').matches;

      if (prefersReducedMotion) {
        setDisplayedTranscript(text);
        setPhase('done');
        return;
      }

      const tokens = tokenizeForStream(text);
      streamTokensRef.current = tokens;
      streamIndexRef.current = 0;
      userScrolledUpRef.current = false;
      setDisplayedTranscript('');
      setPhase('streaming');

      // Adapt streaming pace so short clips feel expressive and long transcripts stay brisk
      const baseDelayMs = tokens.length > 260 ? 14 : tokens.length > 120 ? 22 : 34;

      const step = () => {
        const idx = streamIndexRef.current;
        const list = streamTokensRef.current;
        if (idx >= list.length) {
          streamTimerRef.current = null;
          setDisplayedTranscript(text);
          setPhase('done');
          return;
        }

        const chunkSize = list.length > 400 ? 3 : list.length > 220 ? 2 : 1;
        const nextIdx = Math.min(list.length, idx + chunkSize);
        const slice = list.slice(idx, nextIdx).join('');
        streamIndexRef.current = nextIdx;

        setDisplayedTranscript((prev) => prev + slice);

        // Smoothly follow bottom unless user scrolled upward
        const viewport = transcriptViewportRef.current;
        if (viewport && !userScrolledUpRef.current) {
          viewport.scrollTop = viewport.scrollHeight;
        }

        const endsWithPunctuation = /[.!?។៕\n]\s*$/.test(slice);
        const delay = endsWithPunctuation ? baseDelayMs * 2.1 : baseDelayMs;
        streamTimerRef.current = window.setTimeout(step, delay);
      };

      streamTimerRef.current = window.setTimeout(step, 80);
    },
    [stopStreamAnimation],
  );

  const handleSkipStreaming = useCallback(() => {
    stopStreamAnimation();
    setDisplayedTranscript(fullTranscript);
    setPhase('done');
  }, [fullTranscript, stopStreamAnimation]);

  const uploadAudioForTranscript = useCallback(
    async (clip: CapturedAudioClip) => {
      uploadAbortRef.current?.abort();
      summaryAbortRef.current?.abort();
      stopStreamAnimation();
      stopSummaryStreamAnimation();
      setErrorMessage(null);
      setHasPendingRecording(false);
      setFullTranscript('');
      setDisplayedTranscript('');
      setSummaryText('');
      setDisplayedSummary('');
      setSummaryError(null);
      setIsSummarizing(false);
      setPhase('uploading');

      const controller = new AbortController();
      uploadAbortRef.current = controller;

      try {
        const formData = new FormData();
        formData.append('file', clip.blob, clip.filename);

        const response = await fetch('/api/meeting', {
          method: 'POST',
          body: formData,
          signal: controller.signal,
        });

        const contentType = (response.headers.get('content-type') || '').toLowerCase();
        let data: unknown = null;
        if (contentType.includes('application/json')) {
          data = await response.json();
        } else {
          data = await response.text();
        }

        if (!response.ok) {
          const errObj = (data && typeof data === 'object' ? data : {}) as {
            code?: string;
            error?: string;
            detail?: string;
          };
          if (errObj.code === 'SERVICE_WAKING_UP') {
            throw new Error(t('meeting_error_waking'));
          }
          if (errObj.code === 'MEETING_AUTH_REQUIRED') {
            throw new Error(t('meeting_error_auth'));
          }
          if (errObj.code === 'AUDIO_TOO_LARGE') {
            throw new Error(t('meeting_error_too_large'));
          }
          throw new Error(
            (typeof errObj.error === 'string' && errObj.error) ||
              (typeof errObj.detail === 'string' && errObj.detail) ||
              t('meeting_error_upload'),
          );
        }

        const extracted = extractTranscriptText(data);
        if (!extracted) {
          setFullTranscript('');
          setDisplayedTranscript('');
          setPhase('done');
          setErrorMessage(t('meeting_error_no_speech'));
          return;
        }

        startStreamingReveal(extracted);
      } catch (err) {
        if (err instanceof Error && err.name === 'AbortError') {
          setPhase('idle');
          return;
        }
        const message =
          err instanceof Error && err.message ? err.message : t('meeting_error_upload');
        setErrorMessage(message);
        setPhase('idle');
      } finally {
        if (uploadAbortRef.current === controller) {
          uploadAbortRef.current = null;
        }
      }
    },
    [startStreamingReveal, stopStreamAnimation, stopSummaryStreamAnimation, t],
  );

  const startSummaryReveal = useCallback(
    (text: string) => {
      stopSummaryStreamAnimation();
      setSummaryText(text);

      if (!text.trim()) {
        setDisplayedSummary('');
        return;
      }

      const prefersReducedMotion =
        typeof window !== 'undefined' &&
        typeof window.matchMedia === 'function' &&
        window.matchMedia('(prefers-reduced-motion: reduce)').matches;

      if (prefersReducedMotion) {
        setDisplayedSummary(text);
        return;
      }

      const tokens = tokenizeForStream(text);
      let idx = 0;
      setDisplayedSummary('');
      const baseDelayMs = tokens.length > 200 ? 12 : 22;

      const step = () => {
        if (idx >= tokens.length) {
          summaryStreamTimerRef.current = null;
          setDisplayedSummary(text);
          return;
        }
        const chunkSize = tokens.length > 300 ? 3 : 2;
        const nextIdx = Math.min(tokens.length, idx + chunkSize);
        const slice = tokens.slice(idx, nextIdx).join('');
        idx = nextIdx;
        setDisplayedSummary((prev) => prev + slice);
        summaryStreamTimerRef.current = window.setTimeout(step, baseDelayMs);
      };

      summaryStreamTimerRef.current = window.setTimeout(step, 40);
    },
    [stopSummaryStreamAnimation],
  );

  const handleSummarizeTranscript = useCallback(async () => {
    const sourceText = (fullTranscript || displayedTranscript).trim();
    if (!sourceText || isSummarizing) return;

    summaryAbortRef.current?.abort();
    stopSummaryStreamAnimation();
    setSummaryError(null);
    setSummaryText('');
    setDisplayedSummary('');
    setIsSummarizing(true);

    const controller = new AbortController();
    summaryAbortRef.current = controller;

    try {
      const response = await fetch('/api/meeting-summary', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ text: sourceText }),
        signal: controller.signal,
      });

      const contentType = (response.headers.get('content-type') || '').toLowerCase();
      let data: unknown = null;
      if (contentType.includes('application/json')) {
        data = await response.json();
      } else {
        data = await response.text();
      }

      if (!response.ok) {
        const errObj = (data && typeof data === 'object' ? data : {}) as {
          code?: string;
          error?: string;
          detail?: string;
        };
        if (errObj.code === 'SERVICE_WAKING_UP') {
          throw new Error(t('meeting_error_waking'));
        }
        if (errObj.code === 'MEETING_AUTH_REQUIRED') {
          throw new Error(t('meeting_error_auth'));
        }
        throw new Error(
          (typeof errObj.error === 'string' && errObj.error) ||
            (typeof errObj.detail === 'string' && errObj.detail) ||
            t('meeting_summary_error'),
        );
      }

      const extractedSummary = extractSummaryText(data);
      if (!extractedSummary) {
        setSummaryError(t('meeting_summary_empty'));
        return;
      }

      startSummaryReveal(extractedSummary);
    } catch (err) {
      if (err instanceof Error && err.name === 'AbortError') {
        return;
      }
      const message =
        err instanceof Error && err.message ? err.message : t('meeting_summary_error');
      setSummaryError(message);
    } finally {
      if (summaryAbortRef.current === controller) {
        summaryAbortRef.current = null;
      }
      setIsSummarizing(false);
    }
  }, [
    displayedTranscript,
    fullTranscript,
    isSummarizing,
    startSummaryReveal,
    stopSummaryStreamAnimation,
    t,
  ]);

  const startLiveAudioMeter = useCallback((stream: MediaStream) => {
    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return;

    const audioCtx = new AudioCtx();
    audioContextRef.current = audioCtx;
    if (audioCtx.state === 'suspended') {
      void audioCtx.resume().catch(() => {});
    }
    const source = audioCtx.createMediaStreamSource(stream);
    const analyser = audioCtx.createAnalyser();
    analyser.fftSize = 512;
    analyser.smoothingTimeConstant = 0.66;
    source.connect(analyser);
    analyserRef.current = analyser;

    const freqData = new Uint8Array(analyser.frequencyBinCount);
    const timeData = new Uint8Array(analyser.fftSize);
    const binHz = audioCtx.sampleRate / (2 * freqData.length);
    const minVocalBin = Math.max(1, Math.floor(85 / binHz));
    const maxVocalBin = Math.min(
      freqData.length - 1,
      Math.max(minVocalBin + 32, Math.ceil(4600 / binHz)),
    );

    const sampleLoop = (now: number) => {
      const node = analyserRef.current;
      if (!node) return;

      node.getByteTimeDomainData(timeData);
      node.getByteFrequencyData(freqData);

      const prevLevel = voiceTuneRef.current.level;
      const tune = analyzeVoiceTune(timeData, freqData, audioCtx.sampleRate, prevLevel);
      voiceTuneRef.current = tune;
      audioLevelRef.current = tune.level;

      // Map 32 visualizer bins directly across the active human vocal range (85 Hz - 4.6 kHz)
      const bins = frequencyBinsRef.current;
      const vocalSpan = maxVocalBin - minVocalBin;
      for (let i = 0; i < bins.length; i += 1) {
        const startBin = minVocalBin + Math.floor((i / bins.length) * vocalSpan);
        const endBin = Math.max(
          startBin + 1,
          minVocalBin + Math.floor(((i + 1) / bins.length) * vocalSpan),
        );
        let peak = 0;
        for (let b = startBin; b < endBin && b < freqData.length; b += 1) {
          if (freqData[b] > peak) peak = freqData[b];
        }
        bins[i] = Math.min(1, (peak / 255) * 1.18);
      }

      // Update mirrored 24-bar voice-tune equalizer directly via GPU scaleY transforms (~20fps, zero React re-renders)
      if (now - lastMeterUiUpdateRef.current >= 50) {
        lastMeterUiUpdateRef.current = now;
        const half = 12;
        for (let h = 0; h < half; h += 1) {
          // Logarithmic vocal frequency distribution: center bars = deep bass/warmth, outer bars = bright treble/consonants
          const logT = Math.pow(h / (half - 1), 1.45);
          const binPos = Math.min(bins.length - 1, Math.floor(logT * (bins.length - 1)));
          const mag = bins[binPos] ?? 0;
          // Natural dynamic curve without clipping flat across all bars
          const shaped = Math.pow(Math.max(0, Math.min(1, mag)), 1.45) * 0.88;
          const boosted = Math.max(0.14, Math.min(0.98, 0.1 + shaped));
          const pct = String(Math.round(boosted * 100));
          const leftEl = meterBarRefs.current[half - 1 - h];
          const rightEl = meterBarRefs.current[half + h];
          const glowColor =
            h < 4
              ? 'rgba(232, 121, 249, 0.85)'
              : h < 8
                ? 'rgba(139, 92, 246, 0.85)'
                : 'rgba(34, 211, 238, 0.85)';
          const shadow = boosted > 0.48 ? `0 0 8px ${glowColor}` : 'none';
          if (leftEl) {
            leftEl.style.transform = `scaleY(${boosted.toFixed(3)})`;
            leftEl.style.boxShadow = shadow;
            leftEl.dataset.level = pct;
          }
          if (rightEl) {
            rightEl.style.transform = `scaleY(${boosted.toFixed(3)})`;
            rightEl.style.boxShadow = shadow;
            rightEl.dataset.level = pct;
          }
        }
      }

      meterRafRef.current = window.requestAnimationFrame(sampleLoop);
    };

    meterRafRef.current = window.requestAnimationFrame(sampleLoop);
  }, []);

  const handleStartRecording = useCallback(async () => {
    setErrorMessage(null);

    if (
      typeof navigator === 'undefined' ||
      !navigator.mediaDevices ||
      typeof navigator.mediaDevices.getUserMedia !== 'function' ||
      typeof MediaRecorder === 'undefined'
    ) {
      setErrorMessage(t('meeting_error_mic_unsupported'));
      return;
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
        },
      });

      stopStreamAnimation();
      stopSummaryStreamAnimation();
      summaryAbortRef.current?.abort();
      stopTimer();
      setHasPendingRecording(false);
      setAudioClip(null);
      setFullTranscript('');
      setDisplayedTranscript('');
      setSummaryText('');
      setDisplayedSummary('');
      setSummaryError(null);
      setIsSummarizing(false);
      setIsPlayingClip(false);
      if (audioPlayerRef.current) {
        audioPlayerRef.current.pause();
      }

      mediaStreamRef.current = stream;
      recordedChunksRef.current = [];
      discardOnStopRef.current = false;

      const mimeType = pickSupportedRecorderMimeType();
      recorderMimeRef.current = mimeType;

      const recorder = mimeType
        ? new MediaRecorder(stream, { mimeType })
        : new MediaRecorder(stream);
      mediaRecorderRef.current = recorder;

      recorder.ondataavailable = (event) => {
        if (event.data && event.data.size > 0) {
          recordedChunksRef.current.push(event.data);
        }
      };

      recorder.onstop = async () => {
        const shouldDiscard = discardOnStopRef.current;
        const chunks = recordedChunksRef.current;
        const activeMime = recorder.mimeType || recorderMimeRef.current || 'audio/webm';
        const finalDuration = elapsedRef.current;

        stopTimer();
        stopAudioMeterAndTracks();
        mediaRecorderRef.current = null;
        recordedChunksRef.current = [];

        if (shouldDiscard) {
          setElapsedSeconds(0);
          elapsedRef.current = 0;
          setHasPendingRecording(false);
          setPhase('idle');
          return;
        }

        const rawBlob = new Blob(chunks, { type: activeMime });
        if (rawBlob.size === 0) {
          setErrorMessage(t('meeting_error_empty_recording'));
          setHasPendingRecording(false);
          setPhase('idle');
          return;
        }

        // Convert to compact 16 kHz mono WAV when browser audio decoding is supported,
        // ensuring universal compatibility with Whisper / Python ASR backends on HF Spaces.
        const wavBlob = await convertBlobToCompactWav(rawBlob);
        const finalBlob = wavBlob ?? rawBlob;
        const ext = wavBlob ? 'wav' : extensionFromMime(activeMime);
        const stamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
        const filename = `meeting-${stamp}.${ext}`;

        const nextClip: CapturedAudioClip = {
          blob: finalBlob,
          filename,
          url: URL.createObjectURL(finalBlob),
          durationSec: Math.max(1, finalDuration),
          sizeBytes: finalBlob.size,
        };
        setAudioClip(nextClip);

        const validation = validateMeetingAudioFile({
          size: finalBlob.size,
          type: finalBlob.type,
          name: filename,
        });
        if (!validation.ok) {
          setErrorMessage(
            validation.code === 'FILE_TOO_LARGE'
              ? t('meeting_error_too_large')
              : t('meeting_error_empty_recording'),
          );
          setHasPendingRecording(false);
          setPhase('idle');
          return;
        }

        // Keep clip ready so user can click "Upload Voice" at the bottom center of the visualizer
        setHasPendingRecording(true);
        setPhase('idle');
      };

      recorder.start(250);
      startLiveAudioMeter(stream);

      writeRememberedMicAllowed(true);
      setMicPermissionGranted(true);
      setMicDialogOpen(false);
      setMicDialogError(null);
      elapsedRef.current = 0;
      setElapsedSeconds(0);
      setPhase('recording');

      timerIntervalRef.current = window.setInterval(() => {
        elapsedRef.current += 1;
        setElapsedSeconds(elapsedRef.current);
      }, 1000);
    } catch (err) {
      stopAudioMeterAndTracks();
      const name = err instanceof Error ? err.name : '';
      if (name === 'NotAllowedError' || name === 'PermissionDeniedError') {
        startAfterGrantRef.current = true;
        writeRememberedMicAllowed(false);
        setMicPermissionGranted(false);
        setMicDialogState('denied');
        setMicDialogError(t('meeting_mic_dialog_denied_banner'));
        setMicDialogOpen(true);
        setErrorMessage(t('meeting_error_mic_denied'));
      } else if (name === 'NotFoundError' || name === 'DevicesNotFoundError') {
        setErrorMessage(t('meeting_error_mic_not_found'));
      } else {
        setErrorMessage(t('meeting_error_mic_failed'));
      }
      setPhase('idle');
    }
  }, [
    startLiveAudioMeter,
    stopAudioMeterAndTracks,
    stopStreamAnimation,
    stopSummaryStreamAnimation,
    stopTimer,
    t,
  ]);

  const handleRequestMicPermission = useCallback(async () => {
    if (
      typeof navigator === 'undefined' ||
      !navigator.mediaDevices ||
      typeof navigator.mediaDevices.getUserMedia !== 'function'
    ) {
      setMicDialogState('unsupported');
      setMicDialogError(t('meeting_error_mic_unsupported'));
      return;
    }

    setMicRequesting(true);
    setMicDialogError(null);

    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      for (const track of stream.getTracks()) {
        track.stop();
      }
      writeRememberedMicAllowed(true);
      setMicPermissionGranted(true);
      setMicDialogState('prompt');
      setMicDialogOpen(false);
      setErrorMessage(null);

      if (startAfterGrantRef.current) {
        startAfterGrantRef.current = false;
        void handleStartRecording();
      } else {
        showToast(t('meeting_mic_dialog_granted_toast'));
      }
    } catch (err) {
      const name = err instanceof Error ? err.name : '';
      if (name === 'NotFoundError' || name === 'DevicesNotFoundError') {
        setMicDialogError(t('meeting_error_mic_not_found'));
      } else {
        writeRememberedMicAllowed(false);
        setMicPermissionGranted(false);
        setMicDialogState('denied');
        setMicDialogError(t('meeting_mic_dialog_denied_banner'));
      }
    } finally {
      setMicRequesting(false);
    }
  }, [handleStartRecording, showToast, t]);

  const handleTogglePause = useCallback(() => {
    const recorder = mediaRecorderRef.current;
    if (!recorder) return;

    if (recorder.state === 'recording') {
      recorder.pause();
      stopTimer();
      audioLevelRef.current = 0;
      frequencyBinsRef.current.fill(0);
      setPhase('paused');
    } else if (recorder.state === 'paused') {
      recorder.resume();
      setPhase('recording');
      timerIntervalRef.current = window.setInterval(() => {
        elapsedRef.current += 1;
        setElapsedSeconds(elapsedRef.current);
      }, 1000);
    }
  }, [stopTimer]);

  const handleFinishMeeting = useCallback(() => {
    const recorder = mediaRecorderRef.current;
    if (!recorder || recorder.state === 'inactive') return;
    discardOnStopRef.current = false;
    stopTimer();
    try {
      recorder.stop();
    } catch {
      stopAudioMeterAndTracks();
      setPhase('idle');
    }
  }, [stopAudioMeterAndTracks, stopTimer]);

  const handleCancelRecording = useCallback(() => {
    const recorder = mediaRecorderRef.current;
    if (recorder && recorder.state !== 'inactive') {
      discardOnStopRef.current = true;
      stopTimer();
      try {
        recorder.stop();
      } catch {
        stopAudioMeterAndTracks();
        setPhase('idle');
      }
      return;
    }
    uploadAbortRef.current?.abort();
    stopStreamAnimation();
    stopTimer();
    stopAudioMeterAndTracks();
    setPhase('idle');
  }, [stopAudioMeterAndTracks, stopStreamAnimation, stopTimer]);

  const handleFileSelected = useCallback(
    (event: React.ChangeEvent<HTMLInputElement>) => {
      const file = event.target.files?.[0];
      event.target.value = '';
      if (!file) return;

      const validation = validateMeetingAudioFile({
        size: file.size,
        type: file.type,
        name: file.name,
      });
      if (!validation.ok) {
        if (validation.code === 'FILE_TOO_LARGE') {
          setErrorMessage(t('meeting_error_too_large'));
        } else if (validation.code === 'UNSUPPORTED_TYPE') {
          setErrorMessage(t('meeting_error_invalid_type'));
        } else {
          setErrorMessage(t('meeting_error_empty_recording'));
        }
        return;
      }

      setErrorMessage(null);
      setIsPlayingClip(false);
      if (audioPlayerRef.current) {
        audioPlayerRef.current.pause();
      }

      const clip: CapturedAudioClip = {
        blob: file,
        filename: file.name,
        url: URL.createObjectURL(file),
        durationSec: 0,
        sizeBytes: file.size,
      };
      setAudioClip(clip);
      void uploadAudioForTranscript(clip);
    },
    [t, uploadAudioForTranscript],
  );

  const handleTogglePlayClip = useCallback(() => {
    const player = audioPlayerRef.current;
    if (!player) return;
    if (player.paused) {
      void player.play().catch(() => {});
    } else {
      player.pause();
    }
  }, []);

  const handleCopyTranscript = useCallback(async () => {
    const textToCopy = fullTranscript || displayedTranscript;
    if (!textToCopy) return;
    try {
      await navigator.clipboard.writeText(textToCopy);
      setCopied(true);
      showToast(t('meeting_copied_toast'));
      window.setTimeout(() => setCopied(false), 2000);
    } catch {
      showToast(t('failed_to_copy_link'));
    }
  }, [displayedTranscript, fullTranscript, showToast, t]);

  const handleDownloadTranscript = useCallback(() => {
    const textToSave = fullTranscript || displayedTranscript;
    if (!textToSave) return;
    const blob = new Blob([textToSave], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = buildMeetingTranscriptFilename();
    document.body.appendChild(link);
    link.click();
    link.remove();
    URL.revokeObjectURL(url);
    showToast(t('meeting_downloaded_toast'));
  }, [displayedTranscript, fullTranscript, showToast, t]);

  const handleCopySummary = useCallback(async () => {
    const textToCopy = summaryText || displayedSummary;
    if (!textToCopy) return;
    try {
      await navigator.clipboard.writeText(textToCopy);
      setSummaryCopied(true);
      showToast(t('meeting_summary_copied_toast'));
      window.setTimeout(() => setSummaryCopied(false), 2000);
    } catch {
      showToast(t('failed_to_copy_link'));
    }
  }, [displayedSummary, showToast, summaryText, t]);

  const handleDownloadSummary = useCallback(() => {
    const textToSave = summaryText || displayedSummary;
    if (!textToSave) return;
    const blob = new Blob([textToSave], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = buildMeetingSummaryFilename();
    document.body.appendChild(link);
    link.click();
    link.remove();
    URL.revokeObjectURL(url);
    showToast(t('meeting_summary_downloaded_toast'));
  }, [displayedSummary, showToast, summaryText, t]);

  const handleResetMeeting = useCallback(() => {
    uploadAbortRef.current?.abort();
    summaryAbortRef.current?.abort();
    stopStreamAnimation();
    stopSummaryStreamAnimation();
    stopTimer();
    stopAudioMeterAndTracks();
    setIsPlayingClip(false);
    setHasPendingRecording(false);
    setAudioClip(null);
    setElapsedSeconds(0);
    elapsedRef.current = 0;
    setFullTranscript('');
    setDisplayedTranscript('');
    setSummaryText('');
    setDisplayedSummary('');
    setSummaryError(null);
    setIsSummarizing(false);
    setErrorMessage(null);
    setPhase('idle');
  }, [stopAudioMeterAndTracks, stopStreamAnimation, stopSummaryStreamAnimation, stopTimer]);

  const stats = useMemo(
    () => countTranscriptStats(displayedTranscript || fullTranscript),
    [displayedTranscript, fullTranscript],
  );

  const summaryStats = useMemo(
    () => countTranscriptStats(displayedSummary || summaryText),
    [displayedSummary, summaryText],
  );

  const phaseLabel = useMemo(() => {
    switch (phase) {
      case 'recording':
        return t('meeting_state_recording');
      case 'paused':
        return t('meeting_state_paused');
      case 'uploading':
        return t('meeting_state_uploading');
      case 'streaming':
        return t('meeting_state_streaming');
      case 'done':
        return t('meeting_state_done');
      default:
        return hasPendingRecording
          ? t('meeting_state_stopped')
          : t('meeting_state_ready');
    }
  }, [hasPendingRecording, phase, t]);

  const isRecordingOrPaused = phase === 'recording' || phase === 'paused';
  const hasExtractedTranscript = Boolean(fullTranscript || displayedTranscript);
  const isImmersiveFullScreen = isFullscreen || !hasExtractedTranscript;

  const renderVisualizerStage = (fullScreenMode: boolean) => (
    <div
      data-testid={fullScreenMode ? 'meeting-fullscreen-stage' : 'meeting-visualizer-stage'}
      data-fullscreen={isFullscreen ? 'true' : 'false'}
      className={
        isFullscreen
          ? 'fixed inset-0 z-[100] w-screen h-screen overflow-hidden bg-[#040424] text-white select-none'
          : fullScreenMode
            ? 'relative w-full h-full overflow-hidden bg-[#040424] text-white select-none'
            : 'relative w-full h-[360px] sm:h-[450px] rounded-2xl overflow-hidden bg-[#040424] border border-[var(--color-line)] text-white select-none'
      }
    >
      <MeetingRecorderVisualizer
        phase={phase}
        audioLevelRef={audioLevelRef}
        frequencyBinsRef={frequencyBinsRef}
        voiceTuneRef={voiceTuneRef}
        frozen={micDialogOpen}
        className="absolute inset-0 w-full h-full"
      />

      {/* Top Stage Header, Status, Live Timer & Full-Screen Toggle */}
      <div
        className={`absolute inset-x-0 top-0 z-10 flex items-center justify-between gap-4 pointer-events-none bg-gradient-to-b from-[#040424]/75 via-[#040424]/20 to-transparent ${
          fullScreenMode ? 'px-5 sm:px-8 pt-5 pb-10' : 'px-5 pt-4 pb-8'
        }`}
      >
        <div className="flex items-center gap-2.5 min-w-0">
          {fullScreenMode ? (
            <>
              <h1 className="text-sm sm:text-base font-semibold tracking-tight text-white/95 truncate">
                {t('meeting_title')}
              </h1>
              <span aria-hidden="true" className="text-white/30 hidden sm:inline">
                ·
              </span>
            </>
          ) : null}

          <div className="flex items-center gap-2 text-xs font-medium tracking-wide text-white/80 shrink-0">
            {phase === 'recording' ? (
              <span
                aria-hidden="true"
                className="w-2 h-2 rounded-full bg-fuchsia-400 shadow-[0_0_8px_rgba(232,121,249,0.9)]"
              />
            ) : phase === 'uploading' || phase === 'streaming' ? (
              <span
                aria-hidden="true"
                className="w-2 h-2 rounded-full bg-cyan-300 shadow-[0_0_8px_rgba(103,232,249,0.9)]"
              />
            ) : null}
            <span className="whitespace-nowrap">{phaseLabel}</span>
          </div>
        </div>

        <div className="flex items-center gap-3 shrink-0 pointer-events-auto">
          <span
            data-testid="meeting-timer"
            className="font-mono tabular-nums text-sm sm:text-[15px] font-semibold tracking-wider text-white/95"
          >
            {formatMeetingDuration(elapsedSeconds)}
          </span>

          <button
            type="button"
            data-testid="meeting-fullscreen-btn"
            onClick={() => setIsFullscreen((prev) => !prev)}
            aria-label={
              isFullscreen ? t('meeting_fullscreen_exit') : t('meeting_fullscreen_enter')
            }
            title={
              isFullscreen ? t('meeting_fullscreen_exit') : t('meeting_fullscreen_enter')
            }
            className="inline-flex items-center justify-center w-9 h-9 rounded-full border border-white/15 bg-white/10 text-white/90 hover:bg-white/20 hover:text-white active:scale-[0.96] transition-all cursor-pointer"
          >
            {isFullscreen ? (
              <Minimize2 className="w-4 h-4 shrink-0" />
            ) : (
              <Maximize2 className="w-4 h-4 shrink-0" />
            )}
          </button>
        </div>
      </div>

      {/* Bottom-Center Overlay: Live Voice-Tune Spectrum + Primary Visualizer Action Controls */}
      <div
        className={`absolute inset-x-0 bottom-0 z-10 flex flex-col items-center gap-3.5 bg-gradient-to-t from-[#040424]/95 via-[#040424]/55 to-transparent ${
          fullScreenMode ? 'px-5 sm:px-8 pb-6 sm:pb-8 pt-14' : 'px-5 pb-5 pt-10'
        }`}
      >
        {phase === 'recording' ? (
          <div
            aria-hidden="true"
            data-testid="meeting-voice-spectrum"
            className="flex items-center justify-center gap-1 h-8 pointer-events-none"
          >
            {Array.from({ length: 24 }, (_, index) => {
              const distFromCenter = Math.abs(index - 11.5) / 12;
              const barColor =
                distFromCenter < 0.34
                  ? 'rgba(232, 121, 249, 0.92)'
                  : distFromCenter < 0.68
                    ? 'rgba(139, 92, 246, 0.9)'
                    : 'rgba(34, 211, 238, 0.92)';
              return (
                <span
                  key={index}
                  ref={(el) => {
                    meterBarRefs.current[index] = el;
                  }}
                  data-level="14"
                  className="w-1 h-full rounded-full origin-center will-change-transform"
                  style={{
                    transform: 'scaleY(0.14)',
                    background: barColor,
                  }}
                />
              );
            })}
          </div>
        ) : null}

        {/* Inline Error Alert on Full-Screen Stage */}
        {fullScreenMode && errorMessage ? (
          <div
            role="alert"
            className="flex items-start justify-between gap-3 w-full max-w-lg rounded-xl border border-rose-400/35 bg-rose-950/75 px-4 py-2.5 text-xs sm:text-sm text-rose-100"
          >
            <div className="flex items-start gap-2">
              <AlertCircle className="w-4 h-4 shrink-0 mt-0.5 text-rose-300" />
              <span className="leading-relaxed">{errorMessage}</span>
            </div>
            {audioClip && phase !== 'uploading' ? (
              <button
                type="button"
                onClick={() => void uploadAudioForTranscript(audioClip)}
                className="shrink-0 text-xs font-semibold text-white underline underline-offset-2 hover:opacity-80 cursor-pointer"
              >
                {t('retry')}
              </button>
            ) : null}
          </div>
        ) : null}

        {/* Bottom-Center Visualizer Controls */}
        <div className="flex items-center justify-center gap-3">
          {isRecordingOrPaused ? (
            <>
              <button
                type="button"
                data-testid="meeting-pause-btn"
                onClick={handleTogglePause}
                className="inline-flex items-center justify-center gap-2 h-11 min-w-[124px] px-5 rounded-full border border-white/25 bg-white/15 text-white text-sm font-semibold hover:bg-white/25 active:scale-[0.97] transition-all cursor-pointer whitespace-nowrap shrink-0"
              >
                {phase === 'paused' ? (
                  <>
                    <Play className="w-4 h-4 fill-current shrink-0" />
                    <span>{t('meeting_resume_btn')}</span>
                  </>
                ) : (
                  <>
                    <Pause className="w-4 h-4 shrink-0" />
                    <span>{t('meeting_pause_btn')}</span>
                  </>
                )}
              </button>

              <button
                type="button"
                data-testid="meeting-stop-btn"
                onClick={handleFinishMeeting}
                className="inline-flex items-center justify-center gap-2 h-11 min-w-[124px] px-5 rounded-full bg-white text-[#040424] text-sm font-semibold shadow-[0_8px_28px_rgba(232,121,249,0.28)] hover:bg-white/92 active:scale-[0.97] transition-all cursor-pointer whitespace-nowrap shrink-0"
              >
                <Square className="w-3.5 h-3.5 fill-current shrink-0" />
                <span>{t('meeting_stop_btn')}</span>
              </button>
            </>
          ) : phase === 'uploading' ? (
            <>
              <div className="inline-flex items-center justify-center gap-2.5 h-11 px-5 rounded-full border border-white/20 bg-white/12 text-white text-sm font-medium whitespace-nowrap shrink-0">
                <Loader2 className="w-4 h-4 animate-spin shrink-0 text-cyan-300" />
                <span>{t('meeting_uploading_btn')}</span>
              </div>
              <button
                type="button"
                onClick={handleCancelRecording}
                className="inline-flex items-center justify-center h-11 px-4 rounded-full border border-white/20 bg-white/8 text-white/85 text-sm font-medium hover:bg-white/16 transition-colors cursor-pointer whitespace-nowrap shrink-0"
              >
                {t('cancel')}
              </button>
            </>
          ) : hasPendingRecording && audioClip ? (
            <button
              type="button"
              data-testid="meeting-upload-voice-btn"
              onClick={() => void uploadAudioForTranscript(audioClip)}
              className="inline-flex items-center justify-center gap-2.5 h-11 px-6 rounded-full bg-white text-[#040424] text-sm font-semibold shadow-[0_8px_28px_rgba(34,211,238,0.3)] hover:bg-white/92 active:scale-[0.97] transition-all cursor-pointer whitespace-nowrap shrink-0"
            >
              <Upload className="w-4 h-4 shrink-0" />
              <span>{t('meeting_upload_voice_btn')}</span>
            </button>
          ) : (
            <button
              type="button"
              data-testid="meeting-record-btn"
              onClick={() => void handleStartRecording()}
              className="inline-flex items-center justify-center gap-2.5 h-11 px-6 rounded-full bg-white text-[#040424] text-sm font-semibold shadow-[0_8px_28px_rgba(34,211,238,0.26)] hover:bg-white/92 active:scale-[0.97] transition-all cursor-pointer whitespace-nowrap shrink-0"
            >
              <Mic className="w-4 h-4 shrink-0" />
              <span>{t('meeting_record_btn')}</span>
            </button>
          )}
        </div>

        {/* Compact Captured Clip Preview Strip on Full-Screen Stage */}
        {fullScreenMode && audioClip && !isRecordingOrPaused ? (
          <div className="flex items-center gap-3 w-full max-w-md px-3.5 py-2 rounded-xl border border-white/15 bg-white/10 text-white">
            <button
              type="button"
              onClick={handleTogglePlayClip}
              className="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-white/15 border border-white/15 text-white hover:bg-white/25 transition-colors cursor-pointer shrink-0"
              aria-label={isPlayingClip ? t('fun_pause') : t('fun_play')}
            >
              {isPlayingClip ? (
                <Pause className="w-3.5 h-3.5" />
              ) : (
                <Play className="w-3.5 h-3.5 ml-0.5" />
              )}
            </button>

            <div className="min-w-0 flex-1">
              <p className="text-xs font-medium text-white/95 truncate">
                {audioClip.filename}
              </p>
              <p className="text-[11px] text-white/60 tabular-nums">
                {formatAudioSize(audioClip.sizeBytes)}
                {audioClip.durationSec > 0
                  ? ` · ${formatMeetingDuration(audioClip.durationSec)}`
                  : ''}
              </p>
            </div>

            {phase !== 'uploading' ? (
              hasPendingRecording ? (
                <button
                  type="button"
                  data-testid="meeting-discard-btn"
                  onClick={handleResetMeeting}
                  className="inline-flex items-center justify-center w-8 h-8 rounded-lg border border-white/15 bg-white/10 text-white/75 hover:text-rose-300 hover:border-rose-400/40 transition-colors cursor-pointer shrink-0"
                  title={t('meeting_discard_btn')}
                  aria-label={t('meeting_discard_btn')}
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </button>
              ) : (
                <button
                  type="button"
                  onClick={() => void uploadAudioForTranscript(audioClip)}
                  className="inline-flex items-center gap-1.5 px-2.5 h-8 rounded-lg border border-white/15 bg-white/10 text-xs font-medium text-white hover:bg-white/20 transition-colors cursor-pointer shrink-0"
                  title={t('meeting_retry_upload')}
                >
                  <RotateCcw className="w-3.5 h-3.5" />
                  <span>{t('retry')}</span>
                </button>
              )
            ) : null}
          </div>
        ) : null}

        {/* Quiet Secondary Footer Links on Full-Screen Stage */}
        {fullScreenMode && !isRecordingOrPaused && phase !== 'uploading' ? (
          <div className="flex items-center justify-center gap-x-4 gap-y-1.5 flex-wrap text-xs text-white/65">
            {!micPermissionGranted ? (
              <>
                <button
                  type="button"
                  data-testid="meeting-mic-help-btn"
                  onClick={() => {
                    startAfterGrantRef.current = false;
                    setMicDialogOpen(true);
                  }}
                  className="inline-flex items-center gap-1.5 font-medium text-white/70 hover:text-white transition-colors cursor-pointer whitespace-nowrap"
                >
                  <Mic className="w-3.5 h-3.5" />
                  <span>{t('meeting_mic_dialog_reopen_btn')}</span>
                </button>
                <span aria-hidden="true" className="text-white/25">
                  ·
                </span>
              </>
            ) : null}

            <button
              type="button"
              data-testid="meeting-upload-btn"
              onClick={() => fileInputRef.current?.click()}
              className="inline-flex items-center gap-1.5 font-medium text-white/85 hover:text-white transition-colors cursor-pointer whitespace-nowrap"
            >
              <Upload className="w-3.5 h-3.5 text-white/65" />
              <span>{t('meeting_import_file_btn')}</span>
            </button>

            <span aria-hidden="true" className="hidden sm:inline text-white/25">
              ·
            </span>
            <span className="hidden sm:inline text-white/50">
              {t('meeting_formats_hint')}
            </span>
          </div>
        ) : null}
      </div>
    </div>
  );

  if (!isSignedIn) {
    return (
      <div className="h-full w-full overflow-y-auto bg-[var(--color-surface)] text-[var(--color-ink)]">
        <div className="page-enter mx-auto w-full max-w-[1160px] px-4 py-7 pb-14 sm:px-6 lg:px-8">
          <div className="pb-6 border-b border-[var(--color-line)]">
            <div className="max-w-2xl">
              <h1 className="text-2xl sm:text-[28px] font-bold tracking-tight text-[var(--color-ink)] [text-wrap:balance]">
                {t('meeting_title')}
              </h1>
              <p className="mt-1.5 text-sm leading-relaxed text-[var(--color-muted)]">
                {t('meeting_subtitle')}
              </p>
            </div>
          </div>

          <section
            data-testid="meeting-signin-gate"
            className="mt-8 mx-auto max-w-xl rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-8 sm:p-10 text-center shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
          >
            <div className="mx-auto flex h-11 w-11 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
              <Lock className="h-5 w-5" />
            </div>
            <h2 className="mt-4 text-lg font-semibold text-[var(--color-ink)]">
              {t('meeting_signin_title')}
            </h2>
            <p className="mt-2 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('meeting_signin_desc')}
            </p>
            <button
              type="button"
              data-testid="meeting-signin-btn"
              onClick={() => openAuthDialog('signIn')}
              className="mt-6 inline-flex h-10 items-center justify-center rounded-full bg-[var(--color-accent)] px-6 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 cursor-pointer whitespace-nowrap"
            >
              {t('meeting_signin_cta')}
            </button>
          </section>
        </div>
      </div>
    );
  }

  return (
    <div
      className={
        isImmersiveFullScreen && !isFullscreen
          ? 'relative h-full w-full overflow-hidden bg-[#040424] text-white'
          : 'h-full w-full overflow-y-auto text-[var(--color-ink)]'
      }
    >
      {/* Shared hidden file input & audio element */}
      <input
        ref={fileInputRef}
        data-testid="meeting-file-input"
        type="file"
        accept="audio/*,.wav,.mp3,.m4a,.webm,.ogg,.flac"
        onChange={handleFileSelected}
        className="sr-only"
      />
      {audioClip ? (
        <audio
          ref={audioPlayerRef}
          src={audioClip.url}
          onPlay={() => setIsPlayingClip(true)}
          onPause={() => setIsPlayingClip(false)}
          onEnded={() => setIsPlayingClip(false)}
          className="hidden"
        />
      ) : null}

      {/* Full-Screen Portal Overlay (covers sidebar & top bar cleanly) */}
      {isFullscreen && typeof document !== 'undefined'
        ? createPortal(renderVisualizerStage(true), document.body)
        : null}

      {/* Default Edge-to-Edge Full-Screen Visualizer before transcript is extracted */}
      {!hasExtractedTranscript ? (
        !isFullscreen ? (
          <section
            aria-label={t('meeting_recorder_section')}
            className="h-full w-full"
          >
            {renderVisualizerStage(true)}
          </section>
        ) : null
      ) : (
        /* Two-Column Studio once extracted transcript is available */
        <div className="mx-auto w-full max-w-[1140px] px-4 sm:px-6 lg:px-8 py-6 sm:py-8">
          <header className="mb-6 sm:mb-7 pb-5 border-b border-[var(--color-line)]">
            <h1 className="text-2xl sm:text-[30px] font-bold tracking-tight text-[var(--color-ink)] leading-tight">
              {t('meeting_title')}
            </h1>
            <p className="mt-1.5 text-sm sm:text-[15px] text-[var(--color-muted)] max-w-2xl leading-relaxed">
              {t('meeting_subtitle')}
            </p>
            <p className="mt-2.5 text-xs text-[var(--color-muted)] tracking-wide">
              {t('meeting_meta_line')}
            </p>
          </header>

          <div className="grid grid-cols-1 lg:grid-cols-[minmax(380px,500px)_minmax(0,1fr)] gap-6 items-start">
            {/* Acoustic Stage & Controls */}
            <section
              aria-label={t('meeting_recorder_section')}
              className="flex flex-col gap-4"
            >
              {!isFullscreen ? (
                renderVisualizerStage(false)
              ) : (
                <div className="w-full h-[360px] sm:h-[450px] rounded-2xl bg-[#040424] border border-[var(--color-line)]" />
              )}

              {/* Secondary Audio File Import & Format Hint */}
              <div className="flex items-center justify-between gap-3 flex-wrap px-1 w-full">
                <p className="text-xs text-[var(--color-muted)]">
                  {t('meeting_formats_hint')}
                </p>

                {!isRecordingOrPaused && phase !== 'uploading' ? (
                  <div className="flex items-center gap-4">
                    {!micPermissionGranted ? (
                      <button
                        type="button"
                        data-testid="meeting-mic-help-btn"
                        onClick={() => {
                          startAfterGrantRef.current = false;
                          setMicDialogOpen(true);
                        }}
                        className="inline-flex items-center gap-1.5 text-xs font-medium text-[var(--color-muted)] hover:text-[var(--color-ink)] transition-colors cursor-pointer"
                      >
                        <Mic className="w-3.5 h-3.5" />
                        <span>{t('meeting_mic_dialog_reopen_btn')}</span>
                      </button>
                    ) : null}

                    <button
                      type="button"
                      data-testid="meeting-upload-btn"
                      onClick={() => fileInputRef.current?.click()}
                      className="inline-flex items-center gap-1.5 text-xs font-medium text-[var(--color-ink)] hover:opacity-75 transition-opacity cursor-pointer"
                    >
                      <Upload className="w-3.5 h-3.5 text-[var(--color-muted)]" />
                      <span>{t('meeting_import_file_btn')}</span>
                    </button>
                  </div>
                ) : null}
              </div>

              {/* Captured / Uploaded Audio Playback Strip */}
              {audioClip ? (
                <div className="flex items-center gap-3 px-3.5 py-2.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] w-full">
                  <button
                    type="button"
                    onClick={handleTogglePlayClip}
                    className="inline-flex items-center justify-center w-9 h-9 rounded-lg bg-[var(--color-surface)] border border-[var(--color-line)] text-[var(--color-ink)] hover:opacity-80 transition-opacity cursor-pointer shrink-0"
                    aria-label={isPlayingClip ? t('fun_pause') : t('fun_play')}
                  >
                    {isPlayingClip ? (
                      <Pause className="w-4 h-4" />
                    ) : (
                      <Play className="w-4 h-4 ml-0.5" />
                    )}
                  </button>

                  <div className="min-w-0 flex-1">
                    <p className="text-xs font-medium text-[var(--color-ink)] truncate">
                      {audioClip.filename}
                    </p>
                    <p className="text-[11px] text-[var(--color-muted)] tabular-nums">
                      {formatAudioSize(audioClip.sizeBytes)}
                      {audioClip.durationSec > 0
                        ? ` · ${formatMeetingDuration(audioClip.durationSec)}`
                        : ''}
                    </p>
                  </div>

                  {phase !== 'uploading' && !isRecordingOrPaused ? (
                    hasPendingRecording ? (
                      <button
                        type="button"
                        data-testid="meeting-discard-btn"
                        onClick={handleResetMeeting}
                        className="inline-flex items-center justify-center w-8 h-8 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-muted)] hover:text-[var(--color-danger)] hover:border-[var(--color-danger)]/40 transition-colors cursor-pointer shrink-0"
                        title={t('meeting_discard_btn')}
                        aria-label={t('meeting_discard_btn')}
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    ) : (
                      <button
                        type="button"
                        onClick={() => void uploadAudioForTranscript(audioClip)}
                        className="inline-flex items-center gap-1.5 px-2.5 h-8 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] text-xs font-medium text-[var(--color-ink)] hover:opacity-80 transition-opacity cursor-pointer shrink-0"
                        title={t('meeting_retry_upload')}
                      >
                        <RotateCcw className="w-3.5 h-3.5" />
                        <span>{t('retry')}</span>
                      </button>
                    )
                  ) : null}
                </div>
              ) : null}
            </section>

            {/* Right Column: Live Streaming Transcript + Summary */}
            <div className="flex flex-col gap-5 min-w-0">
              {/* Live Streaming Transcript Output */}
              <section
                data-testid="meeting-transcript-panel"
                aria-label={t('meeting_transcript_title')}
                className="page-enter flex flex-col rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] min-h-[340px] overflow-hidden shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
              >
                {/* Panel Header */}
                <div className="flex items-center justify-between gap-3 flex-wrap px-5 py-3.5 border-b border-[var(--color-line)] bg-[var(--color-surface)]/80">
                  <div className="flex items-baseline gap-2.5 min-w-0">
                    <h2 className="text-sm font-semibold text-[var(--color-ink)]">
                      {t('meeting_transcript_title')}
                    </h2>
                    {stats.characters > 0 ? (
                      <span className="text-xs text-[var(--color-muted)] tabular-nums">
                        {t('meeting_stats_line', {
                          words: stats.words,
                          chars: stats.characters,
                        })}
                      </span>
                    ) : null}
                  </div>

                  <div className="flex items-center gap-1.5 flex-wrap">
                    <button
                      type="button"
                      data-testid="meeting-summarize-btn"
                      disabled={isSummarizing || !(fullTranscript || displayedTranscript).trim()}
                      onClick={() => void handleSummarizeTranscript()}
                      className="inline-flex items-center gap-1.5 h-8 px-3 rounded-lg bg-[var(--color-accent)] text-[var(--color-on-accent)] text-xs font-semibold hover:opacity-90 disabled:opacity-50 transition-opacity cursor-pointer whitespace-nowrap shrink-0"
                    >
                      {isSummarizing ? (
                        <Loader2 className="w-3.5 h-3.5 animate-spin shrink-0" />
                      ) : (
                        <FileText className="w-3.5 h-3.5 shrink-0" />
                      )}
                      <span>
                        {isSummarizing
                          ? t('meeting_summarizing_btn')
                          : summaryText
                            ? t('meeting_summary_regenerate_btn')
                            : t('meeting_summarize_btn')}
                      </span>
                    </button>

                    {phase === 'streaming' ? (
                      <button
                        type="button"
                        data-testid="meeting-skip-stream-btn"
                        onClick={handleSkipStreaming}
                        className="inline-flex items-center gap-1.5 h-8 px-2.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] text-xs font-medium text-[var(--color-ink)] hover:opacity-80 transition-opacity cursor-pointer whitespace-nowrap shrink-0"
                      >
                        <FastForward className="w-3.5 h-3.5" />
                        <span>{t('meeting_skip_stream')}</span>
                      </button>
                    ) : null}

                    <button
                      type="button"
                      data-testid="meeting-copy-btn"
                      onClick={() => void handleCopyTranscript()}
                      className="inline-flex items-center gap-1.5 h-8 px-2.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] text-xs font-medium text-[var(--color-ink)] hover:opacity-80 transition-opacity cursor-pointer whitespace-nowrap shrink-0"
                    >
                      {copied ? (
                        <Check className="w-3.5 h-3.5" />
                      ) : (
                        <Copy className="w-3.5 h-3.5" />
                      )}
                      <span>{copied ? t('meeting_copied_btn') : t('meeting_copy_btn')}</span>
                    </button>

                    <button
                      type="button"
                      data-testid="meeting-download-btn"
                      onClick={handleDownloadTranscript}
                      className="inline-flex items-center gap-1.5 h-8 px-2.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] text-xs font-medium text-[var(--color-ink)] hover:opacity-80 transition-opacity cursor-pointer whitespace-nowrap shrink-0"
                    >
                      <Download className="w-3.5 h-3.5" />
                      <span className="hidden sm:inline">{t('meeting_download_btn')}</span>
                    </button>

                    <button
                      type="button"
                      data-testid="meeting-new-btn"
                      onClick={handleResetMeeting}
                      className="inline-flex items-center gap-1.5 h-8 px-2.5 rounded-lg text-xs font-medium text-[var(--color-muted)] hover:text-[var(--color-ink)] hover:bg-[var(--color-surface)] transition-colors cursor-pointer whitespace-nowrap shrink-0"
                    >
                      <span>{t('meeting_new_btn')}</span>
                    </button>
                  </div>
                </div>

                {/* Transcript Viewport */}
                <div
                  ref={transcriptViewportRef}
                  onScroll={(e) => {
                    const el = e.currentTarget;
                    const nearBottom = el.scrollHeight - el.scrollTop - el.clientHeight < 36;
                    userScrolledUpRef.current = !nearBottom;
                  }}
                  className="flex-1 p-5 sm:p-6 overflow-y-auto max-h-[420px]"
                >
                  <article
                    data-testid="meeting-transcript-output"
                    aria-live="polite"
                    className="whitespace-pre-wrap break-words text-[15.5px] sm:text-base leading-[1.9] text-[var(--color-ink)] font-normal"
                  >
                    {displayedTranscript}
                    {phase === 'streaming' ? (
                      <span
                        aria-hidden="true"
                        className="inline-block w-[2px] h-[1.1em] align-[-0.15em] ml-0.5 bg-[var(--color-ink)] animate-pulse"
                      />
                    ) : null}
                  </article>
                </div>
              </section>

              {/* Extracted Summary Panel (appears after clicking Summarize) */}
              {isSummarizing || summaryText || displayedSummary || summaryError ? (
                <section
                  data-testid="meeting-summary-panel"
                  aria-label={t('meeting_summary_title')}
                  className="page-enter flex flex-col rounded-2xl border border-[var(--color-accent)]/30 bg-[var(--color-card)] overflow-hidden shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
                >
                  <div className="flex items-center justify-between gap-3 flex-wrap px-5 py-3.5 border-b border-[var(--color-line)] bg-[var(--color-accent-soft)]/35">
                    <div className="flex items-baseline gap-2.5 min-w-0">
                      <h2 className="text-sm font-semibold text-[var(--color-ink)]">
                        {t('meeting_summary_title')}
                      </h2>
                      {summaryStats.characters > 0 ? (
                        <span className="text-xs text-[var(--color-muted)] tabular-nums">
                          {t('meeting_stats_line', {
                            words: summaryStats.words,
                            chars: summaryStats.characters,
                          })}
                        </span>
                      ) : null}
                    </div>

                    {summaryText || displayedSummary ? (
                      <div className="flex items-center gap-1.5">
                        <button
                          type="button"
                          data-testid="meeting-summary-copy-btn"
                          onClick={() => void handleCopySummary()}
                          className="inline-flex items-center gap-1.5 h-8 px-2.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] text-xs font-medium text-[var(--color-ink)] hover:opacity-80 transition-opacity cursor-pointer whitespace-nowrap shrink-0"
                        >
                          {summaryCopied ? (
                            <Check className="w-3.5 h-3.5" />
                          ) : (
                            <Copy className="w-3.5 h-3.5" />
                          )}
                          <span>
                            {summaryCopied ? t('meeting_copied_btn') : t('meeting_copy_btn')}
                          </span>
                        </button>

                        <button
                          type="button"
                          data-testid="meeting-summary-download-btn"
                          onClick={handleDownloadSummary}
                          className="inline-flex items-center gap-1.5 h-8 px-2.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] text-xs font-medium text-[var(--color-ink)] hover:opacity-80 transition-opacity cursor-pointer whitespace-nowrap shrink-0"
                        >
                          <Download className="w-3.5 h-3.5" />
                          <span className="hidden sm:inline">
                            {t('meeting_download_btn')}
                          </span>
                        </button>
                      </div>
                    ) : null}
                  </div>

                  <div className="p-5 sm:p-6">
                    {isSummarizing ? (
                      <div className="flex items-center gap-2.5 text-sm text-[var(--color-muted)]">
                        <Loader2 className="w-4 h-4 animate-spin shrink-0" />
                        <span>{t('meeting_summarizing_btn')}</span>
                      </div>
                    ) : summaryError ? (
                      <div
                        role="alert"
                        className="flex items-start justify-between gap-3 rounded-xl border border-[var(--color-danger)]/30 bg-[var(--color-danger)]/5 px-4 py-3 text-sm text-[var(--color-danger)]"
                      >
                        <div className="flex items-start gap-2.5">
                          <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
                          <span className="leading-relaxed">{summaryError}</span>
                        </div>
                        <button
                          type="button"
                          onClick={() => void handleSummarizeTranscript()}
                          className="shrink-0 text-xs font-semibold underline underline-offset-2 hover:opacity-80 cursor-pointer"
                        >
                          {t('retry')}
                        </button>
                      </div>
                    ) : (
                      <article
                        data-testid="meeting-summary-output"
                        aria-live="polite"
                        className="whitespace-pre-wrap break-words text-[15.5px] sm:text-base leading-[1.9] text-[var(--color-ink)] font-normal"
                      >
                        {displayedSummary}
                      </article>
                    )}
                  </div>
                </section>
              ) : null}
            </div>
          </div>
        </div>
      )}

      <MicPermissionDialog
        open={micDialogOpen}
        permissionState={micDialogState}
        requesting={micRequesting}
        errorText={micDialogError}
        onRequestPermission={() => void handleRequestMicPermission()}
        onClose={() => {
          startAfterGrantRef.current = false;
          setMicDialogOpen(false);
        }}
      />
    </div>
  );
}
