import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart' as perm;
import 'package:record/record.dart';

import '../core/app_theme.dart';
import '../core/foldable_utils.dart';
import '../core/storage.dart';
import '../dialogs/mic_permission_dialog.dart';
import '../services/meeting_service.dart';
import '../state/app_state.dart';
import '../utils/audio_file_saver.dart';
import '../utils/file_bytes_reader.dart';
import '../utils/meeting_recording_path.dart';
import '../utils/meeting_utils.dart';
import '../widgets/ai_assistant_icon.dart';
import '../widgets/foldable_two_pane.dart';
import '../widgets/meeting_recorder_visualizer.dart';

class _CapturedAudioClip {
  const _CapturedAudioClip({
    required this.bytes,
    required this.filename,
    required this.mimeType,
    required this.durationSec,
    this.tempPath,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
  final int durationSec;
  final String? tempPath;

  int get sizeBytes => bytes.length;
}

class _MicDialogStateNotifier extends ChangeNotifier {
  MicPermissionDialogState permissionState = MicPermissionDialogState.prompt;
  bool requesting = false;
  String? errorText;

  void update({
    MicPermissionDialogState? permissionState,
    bool? requesting,
    String? errorText,
    bool clearError = false,
  }) {
    if (permissionState != null) this.permissionState = permissionState;
    if (requesting != null) this.requesting = requesting;
    if (clearError) {
      this.errorText = null;
    } else if (errorText != null) {
      this.errorText = errorText;
    }
    notifyListeners();
  }
}

class MeetingScreen extends StatefulWidget {
  const MeetingScreen({super.key});

  @override
  State<MeetingScreen> createState() => _MeetingScreenState();
}

class _MeetingScreenState extends State<MeetingScreen> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<double> _audioLevel = ValueNotifier<double>(0.0);
  final ValueNotifier<VoiceTuneSnapshot> _voiceTune =
      ValueNotifier<VoiceTuneSnapshot>(VoiceTuneSnapshot.idle);
  final _MicDialogStateNotifier _micDialogCtrl = _MicDialogStateNotifier();

  StreamSubscription<Amplitude>? _ampSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<void>? _playerCompleteSub;
  Timer? _elapsedTimer;
  Timer? _streamTimer;
  Timer? _summaryStreamTimer;
  Timer? _copiedResetTimer;
  Timer? _summaryCopiedResetTimer;

  VisualizerPhase _phase = VisualizerPhase.idle;
  int _elapsedSeconds = 0;
  List<double> _meterBars = List<double>.filled(24, 0.12);
  _CapturedAudioClip? _audioClip;
  bool _hasPendingRecording = false;
  bool _isPlayingClip = false;
  String? _activeRecordingPath;
  String _activeRecordingExt = 'wav';

  String _fullTranscript = '';
  String _displayedTranscript = '';
  String _summaryText = '';
  String _displayedSummary = '';
  bool _isSummarizing = false;
  String? _summaryError;
  bool _summaryCopied = false;
  bool _savingSummary = false;
  int _summarySeq = 0;

  String? _errorMessage;
  bool _copied = false;
  bool _savingTranscript = false;
  bool _isFullscreen = false;
  int _uploadSeq = 0;

  bool _micPermissionGranted = AppPrefsStorage.meetingMicAllowed;
  bool _micDialogOpen = false;
  bool _startAfterGrant = false;
  bool _wasSignedIn = false;
  bool _didCheckMicForSignedIn = false;

  bool get _isRecordingOrPaused =>
      _phase == VisualizerPhase.recording || _phase == VisualizerPhase.paused;

  bool get _hasExtractedTranscript =>
      _fullTranscript.isNotEmpty || _displayedTranscript.isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_player.setReleaseMode(ReleaseMode.stop));

    _playerStateSub = _player.onPlayerStateChanged.listen((playerState) {
      if (!mounted) return;
      final playing = playerState == PlayerState.playing;
      if (playing != _isPlayingClip) {
        setState(() => _isPlayingClip = playing);
      }
    });

    _playerCompleteSub = _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() => _isPlayingClip = false);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.appState;
    final signedIn = state.isAuthenticated && !state.mustChangePassword;

    if (signedIn && !_didCheckMicForSignedIn) {
      _didCheckMicForSignedIn = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_checkInitialMicPermission());
        }
      });
    } else if (!signedIn && _wasSignedIn) {
      _didCheckMicForSignedIn = false;
      _closeMicPermissionDialogIfOpen();
      _uploadSeq += 1;
      _summarySeq += 1;
      _stopStreamAnimation();
      _stopSummaryStreamAnimation();
      _stopTimer();
      _stopAmplitudeMeter();
      unawaited(_stopRecorderSilently());
      if (_isFullscreen) {
        setState(() => _isFullscreen = false);
      }
    }
    _wasSignedIn = signedIn;
  }

  Future<void> _stopRecorderSilently() async {
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _uploadSeq += 1;
    _summarySeq += 1;
    _elapsedTimer?.cancel();
    _streamTimer?.cancel();
    _summaryStreamTimer?.cancel();
    _copiedResetTimer?.cancel();
    _summaryCopiedResetTimer?.cancel();
    _ampSub?.cancel();
    _playerStateSub?.cancel();
    _playerCompleteSub?.cancel();
    unawaited(_recorder.dispose());
    unawaited(_player.dispose());
    unawaited(deleteTempMeetingRecordingPath(_audioClip?.tempPath));
    unawaited(deleteTempMeetingRecordingPath(_activeRecordingPath));
    _audioLevel.dispose();
    _voiceTune.dispose();
    _micDialogCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkInitialMicPermission() async {
    if (!mounted) return;
    final state = context.appState;
    if (!state.isAuthenticated || state.mustChangePassword) return;

    if (kIsWeb) {
      if (AppPrefsStorage.meetingMicAllowed) {
        setState(() => _micPermissionGranted = true);
        return;
      }
      _micDialogCtrl.update(
        permissionState: MicPermissionDialogState.prompt,
        clearError: true,
      );
      _showMicPermissionDialog();
      return;
    }

    try {
      final status = await perm.Permission.microphone.status;
      if (!mounted) return;
      if (status.isGranted) {
        unawaited(AppPrefsStorage.setMeetingMicAllowed(true));
        setState(() => _micPermissionGranted = true);
        return;
      }
      unawaited(AppPrefsStorage.setMeetingMicAllowed(false));
      if (status.isPermanentlyDenied || status.isRestricted) {
        _micDialogCtrl.update(
          permissionState: MicPermissionDialogState.permanentlyDenied,
          clearError: true,
        );
      } else if (status.isDenied) {
        _micDialogCtrl.update(
          permissionState: MicPermissionDialogState.prompt,
          clearError: true,
        );
      }
      _showMicPermissionDialog();
    } catch (_) {
      // Fallback for desktop platforms without permission_handler implementation
      if (AppPrefsStorage.meetingMicAllowed) {
        setState(() => _micPermissionGranted = true);
        return;
      }
      try {
        final hasPerm = await _recorder.hasPermission();
        if (!mounted) return;
        if (hasPerm) {
          unawaited(AppPrefsStorage.setMeetingMicAllowed(true));
          setState(() => _micPermissionGranted = true);
          return;
        }
      } catch (_) {}
      if (!mounted) return;
      _micDialogCtrl.update(
        permissionState: MicPermissionDialogState.prompt,
        clearError: true,
      );
      _showMicPermissionDialog();
    }
  }

  void _showMicPermissionDialog({
    MicPermissionDialogState? initialState,
    String? errorText,
  }) {
    if (!mounted) return;
    if (initialState != null) {
      _micDialogCtrl.update(
        permissionState: initialState,
        errorText: errorText,
        clearError: errorText == null,
      );
    }
    if (_micDialogOpen) return;

    setState(() => _micDialogOpen = true);
    unawaited(
      showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: Colors.black.withAlpha(153),
      builder: (dialogCtx) {
        return AnimatedBuilder(
          animation: _micDialogCtrl,
          builder: (_, __) {
            return MicPermissionDialog(
              permissionState: _micDialogCtrl.permissionState,
              requesting: _micDialogCtrl.requesting,
              errorText: _micDialogCtrl.errorText,
              onRequestPermission: () =>
                  unawaited(_handleRequestMicPermission()),
              onOpenSettings: kIsWeb
                  ? null
                  : () {
                      unawaited(perm.openAppSettings());
                    },
              onClose: () {
                if (!_micDialogCtrl.requesting) {
                  Navigator.of(dialogCtx).pop();
                }
              },
            );
          },
        );
      },
    ).then((_) {
      if (mounted) {
        setState(() => _micDialogOpen = false);
        _startAfterGrant = false;
      }
    }),
    );
  }

  void _closeMicPermissionDialogIfOpen() {
    if (!_micDialogOpen || !mounted) return;
    Navigator.of(context, rootNavigator: true).maybePop();
  }

  Future<void> _handleRequestMicPermission() async {
    final state = context.appState;
    _micDialogCtrl.update(requesting: true, clearError: true);

    var granted = false;
    var permanentlyDenied = false;

    try {
      if (!kIsWeb) {
        try {
          final status = await perm.Permission.microphone.request();
          granted = status.isGranted;
          permanentlyDenied = status.isPermanentlyDenied || status.isRestricted;
        } catch (_) {
          granted = await _recorder.hasPermission();
        }
      } else {
        granted = await _recorder.hasPermission();
      }
    } catch (_) {
      granted = false;
    }

    if (!mounted) return;

    if (granted) {
      unawaited(AppPrefsStorage.setMeetingMicAllowed(true));
      setState(() {
        _micPermissionGranted = true;
        _errorMessage = null;
      });
      _micDialogCtrl.update(requesting: false, clearError: true);
      final shouldAutoRecord = _startAfterGrant;
      _startAfterGrant = false;
      _closeMicPermissionDialogIfOpen();

      if (shouldAutoRecord) {
        unawaited(_handleStartRecording());
      } else {
        state.showToast(
          state.t('meeting_mic_dialog_granted_toast'),
          type: ToastType.success,
        );
      }
      return;
    }

    unawaited(AppPrefsStorage.setMeetingMicAllowed(false));
    _micDialogCtrl.update(
      requesting: false,
      permissionState: permanentlyDenied
          ? MicPermissionDialogState.permanentlyDenied
          : MicPermissionDialogState.denied,
      errorText: state.t('meeting_mic_dialog_denied_banner'),
    );
  }

  void _stopTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  void _stopStreamAnimation() {
    _streamTimer?.cancel();
    _streamTimer = null;
  }

  void _stopSummaryStreamAnimation() {
    _summaryStreamTimer?.cancel();
    _summaryStreamTimer = null;
  }

  void _stopAmplitudeMeter() {
    _ampSub?.cancel();
    _ampSub = null;
    _audioLevel.value = 0.0;
    _voiceTune.value = VoiceTuneSnapshot.idle;
    if (mounted) {
      setState(() {
        _meterBars = List<double>.filled(24, 0.12);
      });
    }
  }

  void _startStreamingTranscript(String text) {
    _stopStreamAnimation();
    final tokens = tokenizeForStream(text);
    if (tokens.isEmpty) {
      setState(() {
        _isFullscreen = false;
        _fullTranscript = text;
        _displayedTranscript = text;
        _phase = VisualizerPhase.done;
      });
      return;
    }

    setState(() {
      _isFullscreen = false;
      _fullTranscript = text;
      _displayedTranscript = '';
      _phase = VisualizerPhase.streaming;
    });

    var index = 0;
    final batchSize = tokens.length > 260 ? 3 : tokens.length > 120 ? 2 : 1;
    final intervalMs = tokens.length > 200 ? 26 : 38;
    final buf = StringBuffer();

    _streamTimer = Timer.periodic(Duration(milliseconds: intervalMs), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final end = math.min(tokens.length, index + batchSize);
      for (var i = index; i < end; i += 1) {
        buf.write(tokens[i]);
      }
      index = end;

      if (index >= tokens.length) {
        timer.cancel();
        _streamTimer = null;
        setState(() {
          _displayedTranscript = _fullTranscript;
          _phase = VisualizerPhase.done;
        });
      } else {
        setState(() {
          _displayedTranscript = buf.toString();
        });
      }
    });
  }

  void _startSummaryReveal(String text) {
    _stopSummaryStreamAnimation();
    final tokens = tokenizeForStream(text);
    if (tokens.isEmpty) {
      setState(() {
        _summaryText = text;
        _displayedSummary = text;
      });
      return;
    }

    setState(() {
      _summaryText = text;
      _displayedSummary = '';
    });

    var index = 0;
    final batchSize = tokens.length > 300 ? 3 : 2;
    final intervalMs = tokens.length > 200 ? 16 : 24;
    final buf = StringBuffer();

    _summaryStreamTimer =
        Timer.periodic(Duration(milliseconds: intervalMs), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final end = math.min(tokens.length, index + batchSize);
      for (var i = index; i < end; i += 1) {
        buf.write(tokens[i]);
      }
      index = end;

      if (index >= tokens.length) {
        timer.cancel();
        _summaryStreamTimer = null;
        setState(() {
          _displayedSummary = _summaryText;
        });
      } else {
        setState(() {
          _displayedSummary = buf.toString();
        });
      }
    });
  }

  Future<void> _handleSummarizeTranscript() async {
    final state = context.appState;
    final sourceText =
        (_fullTranscript.isNotEmpty ? _fullTranscript : _displayedTranscript)
            .trim();
    if (sourceText.isEmpty || _isSummarizing) return;

    final seq = ++_summarySeq;
    _stopSummaryStreamAnimation();
    setState(() {
      _summaryError = null;
      _summaryText = '';
      _displayedSummary = '';
      _isSummarizing = true;
    });

    try {
      final result = await MeetingService.summarizeTranscript(text: sourceText);
      if (!mounted || seq != _summarySeq) return;
      setState(() => _isSummarizing = false);
      _startSummaryReveal(result.text);
    } on MeetingTranscriptionException catch (err) {
      if (!mounted || seq != _summarySeq) return;
      String friendly;
      if (err.code == 'SERVICE_WAKING_UP') {
        friendly = state.t('meeting_error_waking');
      } else if (err.code == 'MEETING_AUTH_REQUIRED' ||
          err.code == 'UPSTREAM_AUTH_ERROR' ||
          err.code == 'HF_TOKEN_REQUIRED') {
        friendly = state.t('meeting_error_auth');
      } else if (err.code == 'EMPTY_SUMMARY') {
        friendly = state.t('meeting_summary_empty');
      } else if (err.message.trim().isNotEmpty) {
        friendly = err.message.trim();
      } else {
        friendly = state.t('meeting_summary_error');
      }
      setState(() {
        _summaryError = friendly;
        _isSummarizing = false;
      });
    } catch (_) {
      if (!mounted || seq != _summarySeq) return;
      setState(() {
        _summaryError = state.t('meeting_summary_error');
        _isSummarizing = false;
      });
    }
  }

  Future<void> _handleCopySummary() async {
    final state = context.appState;
    final text = _summaryText.isNotEmpty ? _summaryText : _displayedSummary;
    if (text.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _summaryCopied = true);
    state.showToast(
      state.t('meeting_summary_copied_toast'),
      type: ToastType.success,
    );
    _summaryCopiedResetTimer?.cancel();
    _summaryCopiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _summaryCopied = false);
    });
  }

  Future<void> _handleDownloadSummary() async {
    final state = context.appState;
    final text = _summaryText.isNotEmpty ? _summaryText : _displayedSummary;
    if (text.isEmpty || _savingSummary) return;

    setState(() => _savingSummary = true);
    try {
      final filename = buildMeetingSummaryFilename();
      final bytes = Uint8List.fromList(utf8.encode(text));
      final savedPath = await saveAudioFileToDevice(
        bytes: bytes,
        filename: filename,
        mimeType: 'text/plain',
      );
      if (!mounted) return;
      if (savedPath != null && savedPath.isNotEmpty) {
        state.showToast(
          state.t('meeting_summary_saved_file_toast', {'file': filename}),
          type: ToastType.success,
        );
      } else {
        state.showToast(
          state.t('meeting_summary_downloaded_toast'),
          type: ToastType.success,
        );
      }
    } catch (_) {
      if (mounted) {
        state.showToast(state.t('failed_to_copy_link'), type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _savingSummary = false);
    }
  }

  Future<void> _uploadAudioForTranscription(_CapturedAudioClip clip) async {
    final state = context.appState;
    final validation = validateMeetingAudioFile(
      sizeBytes: clip.sizeBytes,
      mimeType: clip.mimeType,
      filename: clip.filename,
    );
    if (!validation.ok) {
      setState(() {
        _errorMessage = validation.error == MeetingFileValidationError.fileTooLarge
            ? state.t('meeting_error_too_large')
            : validation.error == MeetingFileValidationError.unsupportedType
                ? state.t('meeting_error_invalid_type')
                : state.t('meeting_error_empty_recording');
        _phase = VisualizerPhase.idle;
      });
      return;
    }

    final seq = ++_uploadSeq;
    _summarySeq += 1;
    _stopStreamAnimation();
    _stopSummaryStreamAnimation();
    setState(() {
      _errorMessage = null;
      _fullTranscript = '';
      _displayedTranscript = '';
      _summaryText = '';
      _displayedSummary = '';
      _summaryError = null;
      _isSummarizing = false;
      _hasPendingRecording = false;
      _phase = VisualizerPhase.uploading;
    });

    try {
      final result = await MeetingService.transcribeAudio(
        bytes: clip.bytes,
        filename: clip.filename,
        mimeType: clip.mimeType,
      );
      if (!mounted || seq != _uploadSeq) return;
      _startStreamingTranscript(result.text);
    } on MeetingTranscriptionException catch (err) {
      if (!mounted || seq != _uploadSeq) return;
      String friendly;
      if (err.code == 'SERVICE_WAKING_UP') {
        friendly = state.t('meeting_error_waking');
      } else if (err.code == 'UPSTREAM_AUTH_ERROR' ||
          err.code == 'HF_TOKEN_REQUIRED') {
        friendly = state.t('meeting_error_auth');
      } else if (err.code == 'NO_SPEECH') {
        friendly = state.t('meeting_error_no_speech');
      } else if (err.message.trim().isNotEmpty) {
        friendly = err.message.trim();
      } else {
        friendly = state.t('meeting_error_upload');
      }

      setState(() {
        _errorMessage = friendly;
        _hasPendingRecording = true;
        _phase = VisualizerPhase.idle;
      });
    } catch (_) {
      if (!mounted || seq != _uploadSeq) return;
      setState(() {
        _errorMessage = state.t('meeting_error_upload');
        _hasPendingRecording = true;
        _phase = VisualizerPhase.idle;
      });
    }
  }

  Future<void> _handleStartRecording() async {
    final state = context.appState;
    setState(() => _errorMessage = null);

    var hasPerm = false;
    try {
      hasPerm = await _recorder.hasPermission();
    } catch (_) {
      hasPerm = false;
    }

    if (!mounted) return;
    if (!hasPerm) {
      unawaited(AppPrefsStorage.setMeetingMicAllowed(false));
      _startAfterGrant = true;
      _showMicPermissionDialog(
        initialState: MicPermissionDialogState.denied,
        errorText: state.t('meeting_mic_dialog_denied_banner'),
      );
      return;
    }

    try {
      _stopStreamAnimation();
      _stopSummaryStreamAnimation();
      _summarySeq += 1;
      _stopTimer();
      await _player.stop();
      await deleteTempMeetingRecordingPath(_audioClip?.tempPath);
      await deleteTempMeetingRecordingPath(_activeRecordingPath);

      final wavSupported =
          await _recorder.isEncoderSupported(AudioEncoder.wav);
      final encoder = wavSupported ? AudioEncoder.wav : AudioEncoder.aacLc;
      final ext = wavSupported ? 'wav' : 'm4a';
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-')
          .substring(0, 19);
      final filename = 'meeting-$stamp.$ext';
      final path = await createTempMeetingRecordingPath(filename);

      _activeRecordingPath = path.isNotEmpty ? path : null;
      _activeRecordingExt = ext;

      await _recorder.start(
        RecordConfig(
          encoder: encoder,
          sampleRate: 16000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
        ),
        path: path,
      );

      _ampSub?.cancel();
      var barPhase = 0.0;
      var prevLevel = 0.0;
      var smoothedPitch = 0.45;
      _ampSub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 45))
          .listen((amp) {
        if (!mounted || _phase != VisualizerPhase.recording) return;
        // Soft noise gate below -45 dBFS so room silence stays calm while speech blooms immediately
        final rawNorm = ((amp.current + 45.0) / 42.0).clamp(0.0, 1.0);
        final level = rawNorm < 0.06 ? 0.0 : rawNorm;
        final delta = level - prevLevel;
        final isSpeaking = level > 0.08;

        // Track speech dynamics: crisp rapid syllables lift pitch/treble brighter; sustained warm vowels deepen bass
        final peakPulse =
            isSpeaking && delta > 0.055 ? ((delta - 0.04) * 3.8).clamp(0.0, 1.0) : 0.0;
        final targetPitch = isSpeaking
            ? (0.35 + level * 0.32 + peakPulse * 0.34 + 0.14 * math.sin(barPhase * 0.7))
                .clamp(0.08, 0.96)
            : 0.45;
        smoothedPitch += (targetPitch - smoothedPitch) * 0.28;

        final bass = (level * (1.15 - smoothedPitch * 0.5)).clamp(0.0, 1.0);
        final mid = (level * 1.1).clamp(0.0, 1.0);
        final treble = (level * (0.45 + smoothedPitch * 0.75) + peakPulse * 0.35)
            .clamp(0.0, 1.0);

        prevLevel = level;
        _audioLevel.value = level;
        _voiceTune.value = VoiceTuneSnapshot(
          level: level,
          bass: bass,
          mid: mid,
          treble: treble,
          pitchNorm: smoothedPitch,
          peakPulse: peakPulse,
          isSpeaking: isSpeaking,
        );

        barPhase += 0.32 + level * 0.45;
        const half = 12;
        final nextBars = List<double>.filled(24, 0.12);
        for (var h = 0; h < half; h += 1) {
          final wave =
              0.42 + 0.58 * math.sin(barPhase + h * 0.58 + smoothedPitch * 2.2).abs();
          final bandWeight = h < 4 ? bass : (h < 8 ? mid : treble);
          final val = (0.12 + (level * 0.55 + bandWeight * 0.45) * wave)
              .clamp(0.12, 1.0);
          nextBars[half - 1 - h] = val;
          nextBars[half + h] = val;
        }
        setState(() => _meterBars = nextBars);
      });

      unawaited(AppPrefsStorage.setMeetingMicAllowed(true));
      setState(() {
        _micPermissionGranted = true;
        _hasPendingRecording = false;
        _audioClip = null;
        _fullTranscript = '';
        _displayedTranscript = '';
        _summaryText = '';
        _displayedSummary = '';
        _summaryError = null;
        _isSummarizing = false;
        _isPlayingClip = false;
        _elapsedSeconds = 0;
        _phase = VisualizerPhase.recording;
      });

      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _phase != VisualizerPhase.recording) return;
        setState(() => _elapsedSeconds += 1);
      });
    } catch (_) {
      if (!mounted) return;
      _stopTimer();
      _stopAmplitudeMeter();
      setState(() {
        _errorMessage = state.t('meeting_error_mic_failed');
        _phase = VisualizerPhase.idle;
      });
    }
  }

  Future<void> _handlePauseResume() async {
    try {
      if (_phase == VisualizerPhase.recording) {
        await _recorder.pause();
        _audioLevel.value = 0.0;
        if (mounted) {
          setState(() => _phase = VisualizerPhase.paused);
        }
      } else if (_phase == VisualizerPhase.paused) {
        await _recorder.resume();
        if (mounted) {
          setState(() => _phase = VisualizerPhase.recording);
        }
      }
    } catch (_) {
      // Ignore unsupported pause/resume errors on platforms where unavailable
    }
  }

  Future<void> _handleStopRecording() async {
    final state = context.appState;
    _stopTimer();
    _stopAmplitudeMeter();

    try {
      final resultPath = await _recorder.stop();
      if (!mounted) return;

      Uint8List? bytes;
      final resolvedPath =
          (resultPath != null && resultPath.trim().isNotEmpty)
              ? resultPath.trim()
              : _activeRecordingPath;

      if (resolvedPath != null && resolvedPath.isNotEmpty) {
        if (kIsWeb &&
            (resolvedPath.startsWith('blob:') ||
                resolvedPath.startsWith('http'))) {
          final resp = await http.get(Uri.parse(resolvedPath));
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            bytes = resp.bodyBytes;
          }
        } else {
          bytes = await readFileBytesFromPath(resolvedPath);
        }
      }

      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        setState(() {
          _errorMessage = state.t('meeting_error_empty_recording');
          _hasPendingRecording = false;
          _phase = VisualizerPhase.idle;
        });
        return;
      }

      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-')
          .substring(0, 19);
      final ext = _activeRecordingExt;
      final filename = 'meeting-$stamp.$ext';
      final mimeType = mimeTypeFromAudioFilename(filename);

      final clip = _CapturedAudioClip(
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
        durationSec: math.max(1, _elapsedSeconds),
        tempPath: kIsWeb ? null : resolvedPath,
      );
      _activeRecordingPath = null;

      setState(() {
        _audioClip = clip;
        _hasPendingRecording = true;
        _errorMessage = null;
        _phase = VisualizerPhase.idle;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = state.t('meeting_error_empty_recording');
        _hasPendingRecording = false;
        _phase = VisualizerPhase.idle;
      });
    }
  }

  Future<void> _handleUploadPendingVoice() async {
    final clip = _audioClip;
    if (clip == null) return;
    await _uploadAudioForTranscription(clip);
  }

  Future<void> _handlePickAudioFile() async {
    final state = context.appState;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'wav',
          'mp3',
          'm4a',
          'aac',
          'webm',
          'ogg',
          'flac',
          'mp4',
        ],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final picked = result.files.first;
      var bytes = picked.bytes;
      if ((bytes == null || bytes.isEmpty) &&
          picked.path != null &&
          picked.path!.isNotEmpty) {
        bytes = await readFileBytesFromPath(picked.path!);
      }

      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        setState(() => _errorMessage = state.t('meeting_error_empty_recording'));
        return;
      }

      final filename = picked.name.trim().isNotEmpty
          ? picked.name.trim()
          : 'meeting-audio.wav';
      final mimeType = mimeTypeFromAudioFilename(filename);

      final validation = validateMeetingAudioFile(
        sizeBytes: bytes.length,
        mimeType: mimeType,
        filename: filename,
      );
      if (!validation.ok) {
        setState(() {
          _errorMessage =
              validation.error == MeetingFileValidationError.fileTooLarge
                  ? state.t('meeting_error_too_large')
                  : state.t('meeting_error_invalid_type');
        });
        return;
      }

      await _player.stop();
      await deleteTempMeetingRecordingPath(_audioClip?.tempPath);

      final clip = _CapturedAudioClip(
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
        durationSec: 0,
      );

      setState(() {
        _audioClip = clip;
        _isPlayingClip = false;
        _elapsedSeconds = 0;
        _errorMessage = null;
      });

      await _uploadAudioForTranscription(clip);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = state.t('meeting_error_invalid_type'));
    }
  }

  Future<void> _handleToggleClipPlayback() async {
    final clip = _audioClip;
    if (clip == null) return;
    try {
      if (_isPlayingClip) {
        await _player.pause();
      } else {
        await _player.play(BytesSource(clip.bytes, mimeType: clip.mimeType));
      }
    } catch (_) {
      // Ignore playback issues on unsupported codecs
    }
  }

  void _handleSkipStream() {
    _stopStreamAnimation();
    setState(() {
      _displayedTranscript = _fullTranscript;
      _phase = VisualizerPhase.done;
    });
  }

  Future<void> _handleCopyTranscript() async {
    final state = context.appState;
    final text =
        _fullTranscript.isNotEmpty ? _fullTranscript : _displayedTranscript;
    if (text.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    state.showToast(state.t('meeting_copied_toast'), type: ToastType.success);
    _copiedResetTimer?.cancel();
    _copiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _handleDownloadTranscript() async {
    final state = context.appState;
    final text =
        _fullTranscript.isNotEmpty ? _fullTranscript : _displayedTranscript;
    if (text.isEmpty || _savingTranscript) return;

    setState(() => _savingTranscript = true);
    try {
      final filename = buildMeetingTranscriptFilename();
      final bytes = Uint8List.fromList(utf8.encode(text));
      final savedPath = await saveAudioFileToDevice(
        bytes: bytes,
        filename: filename,
        mimeType: 'text/plain',
      );
      if (!mounted) return;
      if (savedPath != null && savedPath.isNotEmpty) {
        state.showToast(
          state.t('meeting_saved_file_toast', {'file': filename}),
          type: ToastType.success,
        );
      } else {
        state.showToast(
          state.t('meeting_downloaded_toast'),
          type: ToastType.success,
        );
      }
    } catch (_) {
      if (mounted) {
        state.showToast(state.t('failed_to_copy_link'), type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _savingTranscript = false);
    }
  }

  Future<void> _handleResetMeeting() async {
    _uploadSeq += 1;
    _summarySeq += 1;
    _stopStreamAnimation();
    _stopSummaryStreamAnimation();
    _stopTimer();
    _stopAmplitudeMeter();
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {}
    try {
      await _player.stop();
    } catch (_) {}
    await deleteTempMeetingRecordingPath(_audioClip?.tempPath);
    await deleteTempMeetingRecordingPath(_activeRecordingPath);
    _activeRecordingPath = null;

    if (!mounted) return;
    setState(() {
      _isPlayingClip = false;
      _hasPendingRecording = false;
      _audioClip = null;
      _elapsedSeconds = 0;
      _fullTranscript = '';
      _displayedTranscript = '';
      _summaryText = '';
      _displayedSummary = '';
      _summaryError = null;
      _isSummarizing = false;
      _errorMessage = null;
      _phase = VisualizerPhase.idle;
    });
  }

  String _phaseLabel(AppState state) {
    switch (_phase) {
      case VisualizerPhase.recording:
        return state.t('meeting_state_recording');
      case VisualizerPhase.paused:
        return state.t('meeting_state_paused');
      case VisualizerPhase.uploading:
        return state.t('meeting_state_uploading');
      case VisualizerPhase.streaming:
        return state.t('meeting_state_streaming');
      case VisualizerPhase.done:
        return state.t('meeting_state_done');
      case VisualizerPhase.idle:
        return _hasPendingRecording
            ? state.t('meeting_state_stopped')
            : state.t('meeting_state_ready');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final isSignedIn = state.isAuthenticated && !state.mustChangePassword;
    final foldInfo = FoldableLayoutInfo.of(context);
    final size = foldInfo.size;
    final isWide = size.width >= 960;

    if (!isSignedIn) {
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          isWide ? 32 : 16,
          isWide ? 28 : 20,
          isWide ? 32 : 16,
          36,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: c.line)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.t('meeting_title'),
                        style: TextStyle(
                          fontSize: isWide ? 28 : 23,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: c.ink,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Text(
                          state.t('meeting_subtitle'),
                          style: TextStyle(
                            fontSize: isWide ? 14.5 : 13.5,
                            color: c.muted,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: c.accent.withAlpha(70),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.lock_outline_rounded,
                              size: 22,
                              color: c.accent,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            state.t('meeting_signin_title'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            state.t('meeting_signin_desc'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: c.muted,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 22),
                          FilledButton(
                            onPressed: () => state.openAuthDialog(
                              mode: AuthDialogMode.signIn,
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: c.accent,
                              foregroundColor: c.onAccent,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                            child: Text(
                              state.t('meeting_signin_cta'),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_isFullscreen) {
      return _buildVisualizerStage(
        c: c,
        state: state,
        fullScreenMode: true,
        stageHeight: size.height,
      );
    }

    final stageHeight = _hasExtractedTranscript
        ? (isWide ? 450.0 : 370.0)
        : (isWide
            ? (size.height * 0.58).clamp(440.0, 540.0)
            : (size.height * 0.48).clamp(360.0, 440.0));

    final recorderColumn = _buildRecorderSection(
      context: context,
      c: c,
      state: state,
      stageHeight: stageHeight,
    );

    final transcriptColumn = _hasExtractedTranscript
        ? _buildTranscriptPanel(context: context, c: c, state: state)
        : null;

    // Physical Book/Tabletop hinge layout keeps the 3D sphere and transcript on separate halves.
    if ((foldInfo.hasVerticalHinge || foldInfo.isTabletopPosture) &&
        _hasExtractedTranscript) {
      return FoldableTwoPane(
        firstPaneRatio: 0.46,
        flatGap: 20,
        firstPaneTopAlign: false,
        firstPane: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isWide ? 24 : 16,
            18,
            12,
            28,
          ),
          child: recorderColumn,
        ),
        secondPane: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            12,
            18,
            isWide ? 24 : 16,
            28,
          ),
          child: transcriptColumn!,
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isWide ? 32 : foldInfo.isCompactCover ? 10 : 16,
        isWide ? 28 : 20,
        isWide ? 32 : foldInfo.isCompactCover ? 10 : 16,
        36,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1140),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Editorial Header
              Container(
                padding: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      margin: const EdgeInsets.only(top: 2),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.accent.withAlpha(70)),
                      ),
                      alignment: Alignment.center,
                      child: AiAssistantIcon(size: 20, color: c.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.t('meeting_title'),
                            style: TextStyle(
                              fontSize: isWide ? 28 : 23,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: c.ink,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: Text(
                              state.t('meeting_subtitle'),
                              style: TextStyle(
                                fontSize: isWide ? 14.5 : 13.5,
                                color: c.muted,
                                height: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            state.t('meeting_meta_line'),
                            style: TextStyle(
                              fontSize: 12,
                              color: c.muted,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Centered big recorder before extraction -> Responsive two-column studio after text is extracted
              if (_hasExtractedTranscript)
                FoldableTwoPane(
                  twoPaneMinWidth: 820,
                  firstPaneRatio: 0.44,
                  flatGap: 24,
                  firstPane: recorderColumn,
                  secondPane: transcriptColumn!,
                )
              else
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: recorderColumn,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVisualizerStage({
    required AppColors c,
    required AppState state,
    required bool fullScreenMode,
    required double stageHeight,
  }) {
    return Container(
      height: fullScreenMode ? double.infinity : stageHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF040424),
        borderRadius: fullScreenMode ? BorderRadius.zero : BorderRadius.circular(18),
        border: fullScreenMode ? null : Border.all(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: MeetingRecorderVisualizer(
              phase: _phase,
              audioLevel: _audioLevel,
              voiceTune: _voiceTune,
              frozen: _micDialogOpen,
            ),
          ),

          // Top Stage Status, Live Timer & Full-Screen Toggle
          Positioned(
            top: fullScreenMode ? 18 : 14,
            left: fullScreenMode ? 22 : 18,
            right: fullScreenMode ? 22 : 18,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (fullScreenMode) ...[
                        Flexible(
                          child: Text(
                            state.t('meeting_title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xF2FFFFFF),
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            '·',
                            style: TextStyle(color: Color(0x55FFFFFF)),
                          ),
                        ),
                      ],
                      if (_phase == VisualizerPhase.recording) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFFE879F9),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0xE6E879F9),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (_phase == VisualizerPhase.uploading ||
                          _phase == VisualizerPhase.streaming) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF67E8F9),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0xE667E8F9),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        _phaseLabel(state),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xD9FFFFFF),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatMeetingDuration(_elapsedSeconds),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xF2FFFFFF),
                        fontFeatures: [FontFeature.tabularFigures()],
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: _isFullscreen
                          ? state.t('meeting_fullscreen_exit')
                          : state.t('meeting_fullscreen_enter'),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () =>
                            setState(() => _isFullscreen = !_isFullscreen),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(28),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withAlpha(48),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            _isFullscreen
                                ? Icons.fullscreen_exit_rounded
                                : Icons.fullscreen_rounded,
                            size: 19,
                            color: Colors.white.withAlpha(235),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Bottom-Center Live Spectrum + Inline Error (Fullscreen) + Controls
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                fullScreenMode ? 24 : 18,
                fullScreenMode ? 48 : 36,
                fullScreenMode ? 24 : 18,
                fullScreenMode ? 28 : 18,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Color(0xF2040424),
                    Color(0x73040424),
                    Color(0x00040424),
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_phase == VisualizerPhase.recording) ...[
                    SizedBox(
                      height: 30,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children:
                            List<Widget>.generate(_meterBars.length, (idx) {
                          final lvl = _meterBars[idx];
                          final dist =
                              (idx - (_meterBars.length - 1) / 2.0).abs() /
                                  (_meterBars.length / 2.0);
                          final barColor = dist < 0.34
                              ? const Color(0xEBE879F9)
                              : dist < 0.68
                                  ? const Color(0xE68B5CF6)
                                  : const Color(0xEB22D3EE);
                          return Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 2.0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 65),
                              width: 4,
                              height: (30 * lvl).clamp(4.0, 30.0),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: barColor,
                                boxShadow: lvl > 0.45
                                    ? [
                                        BoxShadow(
                                          color: barColor.withAlpha(150),
                                          blurRadius: 7,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (fullScreenMode &&
                      _errorMessage != null &&
                      _errorMessage!.isNotEmpty) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xBF4C0519),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0x66FB7185)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: Color(0xFFFDA4AF),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFFFFE4E6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  _buildStageControls(state),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecorderSection({
    required BuildContext context,
    required AppColors c,
    required AppState state,
    required double stageHeight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dark Midnight Holographic Orb Stage
        _buildVisualizerStage(
          c: c,
          state: state,
          fullScreenMode: false,
          stageHeight: stageHeight,
        ),

        const SizedBox(height: 12),

        // Subtle Format Hint + Microphone Help + Import Audio File Row
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              state.t('meeting_formats_hint'),
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!_micPermissionGranted)
                  TextButton.icon(
                    onPressed: () => _showMicPermissionDialog(),
                    style: TextButton.styleFrom(
                      foregroundColor: c.muted,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.mic_none_rounded, size: 15),
                    label: Text(
                      state.t('meeting_mic_dialog_reopen_btn'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                TextButton.icon(
                  onPressed: (_isRecordingOrPaused ||
                          _phase == VisualizerPhase.uploading)
                      ? null
                      : _handlePickAudioFile,
                  style: TextButton.styleFrom(
                    foregroundColor: c.ink,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.upload_file_rounded, size: 15),
                  label: Text(
                    state.t('meeting_import_file_btn'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),

        // Error Banner
        if (_errorMessage != null && _errorMessage!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.danger.withAlpha(15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.danger.withAlpha(76)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: 17,
                    color: c.danger,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      fontSize: 13,
                      color: c.danger,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Captured Audio Clip Preview Card
        if (_audioClip != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.line),
            ),
            child: Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _handleToggleClipPlayback,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.line),
                    ),
                    child: Icon(
                      _isPlayingClip
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 19,
                      color: c.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _audioClip!.filename,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (_audioClip!.durationSec > 0)
                            formatMeetingDuration(_audioClip!.durationSec),
                          formatAudioSize(_audioClip!.sizeBytes),
                        ].join(' · '),
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ),
                ),
                if (_phase != VisualizerPhase.uploading &&
                    !_isRecordingOrPaused) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _handleUploadPendingVoice,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.ink,
                      backgroundColor: c.surface,
                      side: BorderSide(color: c.line),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 14),
                    label: Text(
                      state.t('meeting_retry_upload'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: _handleResetMeeting,
                    tooltip: state.t('meeting_discard_btn'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: c.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStageControls(AppState state) {
    if (_isRecordingOrPaused) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            onPressed: _handlePauseResume,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white.withAlpha(34),
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withAlpha(76)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: Icon(
              _phase == VisualizerPhase.paused
                  ? Icons.play_arrow_rounded
                  : Icons.pause_rounded,
              size: 18,
            ),
            label: Text(
              _phase == VisualizerPhase.paused
                  ? state.t('meeting_resume_btn')
                  : state.t('meeting_pause_btn'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: _handleStopRecording,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF040424),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: const Icon(Icons.stop_rounded, size: 18),
            label: Text(
              state.t('meeting_stop_btn'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

    if (_phase == VisualizerPhase.uploading) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(28),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withAlpha(64)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              state.t('meeting_uploading_btn'),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    if (_hasPendingRecording && _audioClip != null) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            onPressed: _handleUploadPendingVoice,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF040424),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: const Icon(Icons.cloud_upload_outlined, size: 18),
            label: Text(
              state.t('meeting_upload_voice_btn'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _handleStartRecording,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withAlpha(26),
              side: BorderSide(color: Colors.white.withAlpha(64)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: const Icon(Icons.mic_rounded, size: 17),
            label: Text(
              state.t('meeting_record_btn'),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    // Default Idle: Single Record Button at bottom center
    return FilledButton.icon(
      onPressed: _handleStartRecording,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF040424),
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      icon: const Icon(Icons.mic_rounded, size: 18),
      label: Text(
        state.t('meeting_record_btn'),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildTranscriptPanel({
    required BuildContext context,
    required AppColors c,
    required AppState state,
  }) {
    final activeText = _displayedTranscript.isNotEmpty
        ? _displayedTranscript
        : _fullTranscript;
    final stats = countTranscriptStats(activeText);
    final activeSummary =
        _displayedSummary.isNotEmpty ? _displayedSummary : _summaryText;
    final hasSummary = activeSummary.isNotEmpty;
    final summaryStats = countTranscriptStats(activeSummary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 320),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Transcript Header Toolbar
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.t('meeting_transcript_title'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          state.t('meeting_stats_line', {
                            'words': stats.words,
                            'chars': stats.characters,
                          }),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (_phase == VisualizerPhase.streaming)
                          OutlinedButton(
                            onPressed: _handleSkipStream,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.ink,
                              side: BorderSide(color: c.line),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              state.t('meeting_skip_stream'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        FilledButton.icon(
                          onPressed: _isSummarizing
                              ? null
                              : _handleSummarizeTranscript,
                          style: FilledButton.styleFrom(
                            backgroundColor: c.accent,
                            foregroundColor: c.onAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: _isSummarizing
                              ? SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: c.onAccent,
                                  ),
                                )
                              : const Icon(Icons.summarize_outlined, size: 14),
                          label: Text(
                            _isSummarizing
                                ? state.t('meeting_summarizing_btn')
                                : hasSummary
                                    ? state.t('meeting_summary_regenerate_btn')
                                    : state.t('meeting_summarize_btn'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _handleCopyTranscript,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.ink,
                            side: BorderSide(color: c.line),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: Icon(
                            _copied ? Icons.check_rounded : Icons.copy_rounded,
                            size: 14,
                          ),
                          label: Text(
                            _copied
                                ? state.t('meeting_copied_btn')
                                : state.t('meeting_copy_btn'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _savingTranscript
                              ? null
                              : _handleDownloadTranscript,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.ink,
                            side: BorderSide(color: c.line),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.download_rounded, size: 14),
                          label: Text(
                            state.t('meeting_download_btn'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _handleResetMeeting,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.ink,
                            side: BorderSide(color: c.line),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 14),
                          label: Text(
                            state.t('meeting_new_btn'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Streaming Transcript Body
              Padding(
                padding: const EdgeInsets.all(20),
                child: SelectableText.rich(
                  TextSpan(
                    style: TextStyle(
                      fontSize: 15.5,
                      height: 1.75,
                      color: c.ink,
                    ),
                    children: [
                      TextSpan(text: _displayedTranscript),
                      if (_phase == VisualizerPhase.streaming)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Container(
                            width: 2.5,
                            height: 18,
                            margin: const EdgeInsets.only(left: 3),
                            decoration: BoxDecoration(
                              color: c.ink,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Summary Error Banner
        if (_summaryError != null && _summaryError!.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.danger.withAlpha(15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.danger.withAlpha(76)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, size: 17, color: c.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _summaryError!,
                    style: TextStyle(
                      fontSize: 13,
                      color: c.danger,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Extracted Summary Card
        if (_isSummarizing || hasSummary) ...[
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.accent.withAlpha(90)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 13, 14, 13),
                  decoration: BoxDecoration(
                    color: c.accentSoft.withAlpha(65),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(17),
                    ),
                    border: Border(bottom: BorderSide(color: c.line)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.t('meeting_summary_title'),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                          ),
                          if (hasSummary) ...[
                            const SizedBox(height: 2),
                            Text(
                              state.t('meeting_stats_line', {
                                'words': summaryStats.words,
                                'chars': summaryStats.characters,
                              }),
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ],
                      ),
                      if (hasSummary)
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _handleCopySummary,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.ink,
                                backgroundColor: c.surface,
                                side: BorderSide(color: c.line),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                minimumSize: Size.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: Icon(
                                _summaryCopied
                                    ? Icons.check_rounded
                                    : Icons.copy_rounded,
                                size: 14,
                              ),
                              label: Text(
                                _summaryCopied
                                    ? state.t('meeting_copied_btn')
                                    : state.t('meeting_copy_btn'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _savingSummary
                                  ? null
                                  : _handleDownloadSummary,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.ink,
                                backgroundColor: c.surface,
                                side: BorderSide(color: c.line),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                minimumSize: Size.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.download_rounded, size: 14),
                              label: Text(
                                state.t('meeting_download_btn'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: _isSummarizing
                      ? Row(
                          children: [
                            SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.muted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              state.t('meeting_summarizing_btn'),
                              style: TextStyle(fontSize: 13.5, color: c.muted),
                            ),
                          ],
                        )
                      : SelectableText(
                          activeSummary,
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.7,
                            color: c.ink,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
