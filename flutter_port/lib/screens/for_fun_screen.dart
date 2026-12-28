import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/env.dart';
import '../core/foldable_utils.dart';
import '../services/khmer_tts_service.dart';
import '../state/app_state.dart';
import '../utils/audio_file_saver.dart';
import '../utils/khmer_tts_utils.dart';
import '../widgets/editorial_icons.dart';
import '../widgets/foldable_two_pane.dart';

class ForFunScreen extends StatefulWidget {
  const ForFunScreen({super.key});

  @override
  State<ForFunScreen> createState() => _ForFunScreenState();
}

class _ForFunScreenState extends State<ForFunScreen>
    with SingleTickerProviderStateMixin {
  static const List<double> _playbackRates = [0.75, 1.0, 1.25, 1.5];
  static final List<double> _idleBars = buildIdleWaveformBars(36);

  final TextEditingController _textCtrl = TextEditingController();
  late final FocusNode _textFocus;
  final AudioPlayer _player = AudioPlayer();

  late final AnimationController _pulseCtrl;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<void>? _completeSub;
  Timer? _copiedResetTimer;

  KhmerVoiceGender _voice = KhmerVoiceGender.woman;
  bool _trimmedNotice = false;
  bool _generating = false;
  String? _errorMessage;
  bool _canRetry = false;
  int _requestSeq = 0;

  KhmerTtsAudioResult? _clip;
  bool _sourceLoaded = false;
  bool _isPlaying = false;
  double _currentSeconds = 0.0;
  double _durationSeconds = 0.0;
  double _playbackRate = 1.0;
  bool _isMuted = false;
  bool _copiedLink = false;
  bool _savingFile = false;

  String get _sharePageUrl => '${Env.shareBaseUrl}/for-fun';

  @override
  void initState() {
    super.initState();
    _textFocus = FocusNode(onKeyEvent: _handleComposerKeyEvent);
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);

    unawaited(_player.setReleaseMode(ReleaseMode.stop));

    _positionSub = _player.onPositionChanged.listen((pos) {
      if (!mounted) return;
      final secs = pos.inMilliseconds / 1000.0;
      if (secs >= kMaxVoiceSeconds) {
        unawaited(_player.pause());
        setState(() {
          _currentSeconds = kMaxVoiceSeconds.toDouble();
          _isPlaying = false;
        });
        return;
      }
      setState(() => _currentSeconds = secs);
    });

    _durationSub = _player.onDurationChanged.listen((dur) {
      if (!mounted) return;
      final secs = dur.inMilliseconds / 1000.0;
      if (secs > 0) {
        setState(() {
          _durationSeconds = math.min(secs, kMaxVoiceSeconds.toDouble());
        });
      }
    });

    _stateSub = _player.onPlayerStateChanged.listen((playerState) {
      if (!mounted) return;
      final playing = playerState == PlayerState.playing;
      if (playing != _isPlaying) {
        setState(() => _isPlaying = playing);
      }
    });

    _completeSub = _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _currentSeconds = _effectiveDuration;
      });
    });
  }

  @override
  void dispose() {
    _requestSeq += 1;
    _copiedResetTimer?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _stateSub?.cancel();
    _completeSub?.cancel();
    unawaited(_player.dispose());
    _pulseCtrl.dispose();
    _textCtrl.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  KeyEventResult _handleComposerKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.enter &&
        (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed) &&
        !_generating) {
      unawaited(_handleGenerate());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  double get _effectiveDuration {
    if (_durationSeconds > 0) {
      return math.min(_durationSeconds, kMaxVoiceSeconds.toDouble());
    }
    final hint = _clip?.durationHintSeconds ?? 0.0;
    if (hint > 0) {
      return math.min(hint, kMaxVoiceSeconds.toDouble());
    }
    final est = estimateVoiceDurationSeconds(_clip?.sourceText ?? _textCtrl.text);
    return math.min(est.toDouble(), kMaxVoiceSeconds.toDouble());
  }

  void _handleTextChanged(String nextRaw) {
    final rawLength = countUnicodeChars(nextRaw);
    if (rawLength > kMaxKhmerTtsChars) {
      final clamped = clampKhmerTtsText(nextRaw, maxChars: kMaxKhmerTtsChars);
      _textCtrl.value = TextEditingValue(
        text: clamped,
        selection: TextSelection.collapsed(offset: clamped.length),
      );
      setState(() {
        _trimmedNotice = true;
        _errorMessage = null;
        _canRetry = false;
      });
    } else {
      setState(() {
        if (_trimmedNotice) _trimmedNotice = false;
        if (_errorMessage != null) {
          _errorMessage = null;
          _canRetry = false;
        }
      });
    }
  }

  void _applyPreset(KhmerVoicePreset preset) {
    if (_generating) return;
    final clamped = clampKhmerTtsText(preset.text, maxChars: kMaxKhmerTtsChars);
    _textCtrl.value = TextEditingValue(
      text: clamped,
      selection: TextSelection.collapsed(offset: clamped.length),
    );
    setState(() {
      _trimmedNotice = false;
      _errorMessage = null;
      _canRetry = false;
    });
    _textFocus.requestFocus();
  }

  void _handleClearText() {
    if (_generating) return;
    _textCtrl.clear();
    setState(() {
      _trimmedNotice = false;
      _errorMessage = null;
      _canRetry = false;
    });
    _textFocus.requestFocus();
  }

  Future<void> _handleDiscardClip() async {
    try {
      await _player.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _clip = null;
      _sourceLoaded = false;
      _isPlaying = false;
      _currentSeconds = 0.0;
      _durationSeconds = 0.0;
    });
    context.appStateRead.showToast(
      context.appStateRead.t('fun_clip_discarded_toast'),
    );
  }

  Future<void> _handleGenerate() async {
    final state = context.appStateRead;
    final validation = validateKhmerTtsInput(_textCtrl.text);
    if (!validation.valid) {
      final key = validation.errorKey ?? 'fun_error_generic';
      setState(() {
        _errorMessage = state.t(key, {'max': kMaxKhmerTtsChars});
        _canRetry = false;
      });
      return;
    }

    final seq = ++_requestSeq;
    setState(() {
      _generating = true;
      _errorMessage = null;
      _canRetry = false;
    });

    try {
      final result = await KhmerTtsService.generateVoice(
        text: _textCtrl.text,
        voice: _voice,
      );
      if (!mounted || seq != _requestSeq) return;

      try {
        await _player.stop();
      } catch (_) {}

      var loaded = false;
      try {
        await _player.setSource(
          BytesSource(result.bytes, mimeType: result.mimeType),
        );
        await _player.setVolume(_isMuted ? 0.0 : 1.0);
        await _player.setPlaybackRate(_playbackRate);
        loaded = true;
      } catch (_) {
        loaded = false;
      }

      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _clip = result;
        _sourceLoaded = loaded;
        _isPlaying = false;
        _currentSeconds = 0.0;
        _durationSeconds = result.durationHintSeconds ?? 0.0;
      });
      state.showToast(state.t('fun_clip_ready_toast'), type: ToastType.success);
    } on KhmerTtsException catch (err) {
      if (!mounted || seq != _requestSeq) return;
      String message;
      if (err.code == 'SERVICE_WAKING_UP') {
        message = state.t('fun_error_model_loading');
      } else if (err.code == 'fun_error_empty' ||
          err.code == 'fun_error_too_long' ||
          err.code == 'fun_error_khmer_required') {
        message = state.t(err.code!, {'max': kMaxKhmerTtsChars});
      } else if (err.message.trim().isNotEmpty) {
        message = err.message.trim();
      } else {
        message = state.t('fun_error_generic');
      }
      setState(() {
        _errorMessage = message;
        _canRetry = err.canRetry;
      });
    } catch (_) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _errorMessage = state.t('fun_error_generic');
        _canRetry = true;
      });
    } finally {
      if (mounted && seq == _requestSeq) {
        setState(() => _generating = false);
      }
    }
  }

  Future<void> _togglePlayPause() async {
    final clip = _clip;
    if (clip == null) return;

    if (_isPlaying) {
      await _player.pause();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }

    try {
      final cap = _effectiveDuration > 0
          ? _effectiveDuration
          : kMaxVoiceSeconds.toDouble();
      final atEnd = _currentSeconds >= math.max(0.1, cap - 0.08);
      if (atEnd || !_sourceLoaded) {
        setState(() => _currentSeconds = 0.0);
        await _player.play(
          BytesSource(clip.bytes, mimeType: clip.mimeType),
        );
        _sourceLoaded = true;
      } else {
        await _player.resume();
      }
      await _player.setVolume(_isMuted ? 0.0 : 1.0);
      await _player.setPlaybackRate(_playbackRate);
      if (mounted) setState(() => _isPlaying = true);
    } catch (_) {
      if (mounted) setState(() => _isPlaying = false);
    }
  }

  Future<void> _handleReplay() async {
    final clip = _clip;
    if (clip == null) return;
    setState(() => _currentSeconds = 0.0);
    try {
      await _player.stop();
      await _player.play(
        BytesSource(clip.bytes, mimeType: clip.mimeType),
      );
      _sourceLoaded = true;
      await _player.setVolume(_isMuted ? 0.0 : 1.0);
      await _player.setPlaybackRate(_playbackRate);
      if (mounted) setState(() => _isPlaying = true);
    } catch (_) {
      if (mounted) setState(() => _isPlaying = false);
    }
  }

  Future<void> _toggleMute() async {
    final nextMuted = !_isMuted;
    setState(() => _isMuted = nextMuted);
    try {
      await _player.setVolume(nextMuted ? 0.0 : 1.0);
    } catch (_) {}
  }

  Future<void> _setPlaybackRate(double rate) async {
    setState(() => _playbackRate = rate);
    try {
      await _player.setPlaybackRate(rate);
    } catch (_) {}
  }

  Future<void> _seekToRatio(double ratio) async {
    final clip = _clip;
    if (clip == null) return;
    final dur = _effectiveDuration;
    if (dur <= 0) return;

    final clamped = ratio.clamp(0.0, 1.0);
    final targetSecs = clamped * dur;
    setState(() => _currentSeconds = targetSecs);
    try {
      if (!_sourceLoaded) {
        await _player.setSource(
          BytesSource(clip.bytes, mimeType: clip.mimeType),
        );
        _sourceLoaded = true;
      }
      await _player.seek(Duration(milliseconds: (targetSecs * 1000).round()));
    } catch (_) {}
  }

  Future<void> _handleDownload() async {
    final clip = _clip;
    if (clip == null || _savingFile) return;
    final state = context.appStateRead;
    final filename = buildVoiceDownloadFilename(clip.mimeType);

    setState(() => _savingFile = true);
    try {
      final saved = await saveAudioFileToDevice(
        bytes: clip.bytes,
        filename: filename,
        mimeType: clip.mimeType,
      );
      if (!mounted) return;
      if (saved != null && saved.isNotEmpty) {
        state.showToast(
          state.t('fun_saved_file_toast', {'file': filename}),
          type: ToastType.success,
        );
      } else {
        state.showToast(state.t('fun_downloaded_toast'), type: ToastType.success);
      }
    } catch (_) {
      if (mounted) {
        state.showToast(
          state.t('fun_download_failed_toast'),
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _savingFile = false);
    }
  }

  Future<void> _handleNativeShareAudio() async {
    final clip = _clip;
    if (clip == null) return;
    final state = context.appStateRead;
    final filename = buildVoiceDownloadFilename(clip.mimeType);

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              clip.bytes,
              mimeType: clip.mimeType,
              name: filename,
            ),
          ],
          subject: state.t('fun_title'),
          text: clip.sourceText,
        ),
      );
      return;
    } catch (_) {
      // Fall back to copying the studio link
    }

    try {
      await Clipboard.setData(ClipboardData(text: _sharePageUrl));
      state.showToast(state.t('fun_share_fallback_toast'));
    } catch (_) {
      state.showToast(state.t('failed_to_copy_link'), type: ToastType.error);
    }
  }

  Future<void> _handleCopyLink() async {
    final state = context.appStateRead;
    try {
      await Clipboard.setData(ClipboardData(text: _sharePageUrl));
      if (!mounted) return;
      setState(() => _copiedLink = true);
      state.showToast(state.t('link_copied'), type: ToastType.success);
      _copiedResetTimer?.cancel();
      _copiedResetTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => _copiedLink = false);
      });
    } catch (_) {
      state.showToast(state.t('failed_to_copy_link'), type: ToastType.error);
    }
  }

  Future<void> _openSocialShare(VoiceSharePlatform platform) async {
    final clip = _clip;
    if (clip == null) return;
    final state = context.appStateRead;
    final url = buildVoiceSocialShareUrl(platform, _sharePageUrl, clip.sourceText);
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      state.showToast(
        state.t('could_not_open_share_page'),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final foldInfo = FoldableLayoutInfo.of(context);
    final isWide = foldInfo.size.width >= 640;
    final useTwoPane =
        foldInfo.shouldUseTwoPane(minWidth: 920) || foldInfo.isTabletopPosture;

    final currentText = _textCtrl.text;
    final charCount = countUnicodeChars(currentText);
    final estimatedSeconds = estimateVoiceDurationSeconds(currentText);
    final capacityRatio = (charCount / kMaxKhmerTtsChars).clamp(0.0, 1.0);
    final isAtLimit = charCount >= kMaxKhmerTtsChars;
    final isNearLimit = charCount >= (kMaxKhmerTtsChars * 0.85).floor();
    final amberColor =
        context.isDarkMode ? const Color(0xFFFBBF24) : const Color(0xFFD97706);

    final effectiveDur = _effectiveDuration;
    final progressRatio =
        effectiveDur > 0 ? (_currentSeconds / effectiveDur).clamp(0.0, 1.0) : 0.0;
    final clip = _clip;

    final studioBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                // Obsidian AI Acoustic Studio Banner
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF070B18),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFF334155).withAlpha(140),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: c.accent.withAlpha(24),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0.45,
                          child: Image.asset(
                            'assets/images/ai_voice_acoustic.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                const Color(0xFF070B18).withAlpha(235),
                                const Color(0xFF0F172A).withAlpha(195),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(isWide ? 24 : 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [c.accent, c.aiCyan],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: c.accent.withAlpha(90),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: const ForFunVoiceIcon(
                                    size: 24,
                                    color: Colors.white,
                                    active: true,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        state.t('fun_title'),
                                        style: TextStyle(
                                          fontSize: isWide ? 24 : 20,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        state.t('fun_meta_line'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: c.aiCyan,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              state.t('fun_subtitle'),
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.6,
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Khmer Text Composer Card
                Builder(builder: (context) {
                  final composerCard = Container(
                    padding: EdgeInsets.all(isWide ? 20 : 16),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      // Starter Presets
                      Text(
                        state.t('fun_presets_label'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: kKhmerVoicePresets.map((preset) {
                          final selected =
                              currentText.trim() == preset.text.trim();
                          return InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _generating
                                ? null
                                : () => _applyPreset(preset),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: selected ? c.accent : c.field,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected ? c.accent : c.line,
                                ),
                              ),
                              child: Text(
                                state.t(preset.labelKey),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: selected ? c.onAccent : c.ink,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),

                      // Label + live char / duration counters
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            state.t('fun_input_label'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                state.t('fun_chars_counter', {
                                  'count': charCount,
                                  'max': kMaxKhmerTtsChars,
                                }),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: (isAtLimit || isNearLimit)
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: isAtLimit
                                      ? c.danger
                                      : isNearLimit
                                          ? amberColor
                                          : c.muted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '·',
                                  style: TextStyle(color: c.line),
                                ),
                              ),
                              Text(
                                state.t('fun_duration_estimate', {
                                  'seconds': estimatedSeconds,
                                  'max': kMaxVoiceSeconds,
                                }),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: c.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Multiline Khmer TextField
                      TextField(
                        controller: _textCtrl,
                        focusNode: _textFocus,
                        enabled: !_generating,
                        minLines: 4,
                        maxLines: 6,
                        keyboardType: TextInputType.multiline,
                        onChanged: _handleTextChanged,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.75,
                          color: c.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: state.t('fun_input_placeholder'),
                          hintStyle: TextStyle(
                            fontSize: 14.5,
                            color: c.muted.withAlpha(190),
                          ),
                          filled: true,
                          fillColor: c.field,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: c.line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: c.line),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: c.accent, width: 1.4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 40s Capacity Progress Track
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          height: 6,
                          color: c.field,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: capacityRatio,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              color: isAtLimit
                                  ? c.danger
                                  : isNearLimit
                                      ? amberColor
                                      : c.accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Privacy / Trim / Limit note + Desktop shortcut hint
                      Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 14,
                            color: isAtLimit ? c.danger : c.muted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _trimmedNotice
                                  ? state.t('fun_trimmed_notice', {
                                      'max': kMaxKhmerTtsChars,
                                    })
                                  : isAtLimit
                                      ? state.t('fun_limit_reached', {
                                          'max': kMaxKhmerTtsChars,
                                        })
                                      : state.t('fun_no_history_note'),
                              style: TextStyle(
                                fontSize: 12,
                                color: isAtLimit ? c.danger : c.muted,
                              ),
                            ),
                          ),
                          if (isWide) ...[
                            const SizedBox(width: 12),
                            Text(
                              state.t('fun_shortcut_hint'),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.muted,
                              ),
                            ),
                          ],
                        ],
                      ),

                      // Inline Error Banner
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: c.danger.withAlpha(16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.danger.withAlpha(90)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.error_outline_rounded,
                                  size: 16,
                                  color: c.danger,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: c.danger,
                                  ),
                                ),
                              ),
                              if (_canRetry) ...[
                                const SizedBox(width: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: _generating ? null : _handleGenerate,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: c.danger.withAlpha(110),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.refresh_rounded,
                                          size: 14,
                                          color: c.danger,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          state.t('retry'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: c.danger,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Voice Selector & Generate Actions
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          // Woman / Man Voice Selector
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                state.t('fun_voice_label'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: c.muted,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: c.field,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: c.line),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _SegmentedOption(
                                      label: state.t('fun_voice_woman'),
                                      selected:
                                          _voice == KhmerVoiceGender.woman,
                                      disabled: _generating,
                                      onTap: () => setState(
                                        () => _voice = KhmerVoiceGender.woman,
                                      ),
                                    ),
                                    _SegmentedOption(
                                      label: state.t('fun_voice_man'),
                                      selected: _voice == KhmerVoiceGender.man,
                                      disabled: _generating,
                                      onTap: () => setState(
                                        () => _voice = KhmerVoiceGender.man,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // Clear & Generate buttons
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (currentText.isNotEmpty) ...[
                                OutlinedButton(
                                  onPressed:
                                      _generating ? null : _handleClearText,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: c.ink,
                                    side: BorderSide(color: c.line),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                  ),
                                  child: Text(
                                    state.t('fun_clear_btn'),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              FilledButton(
                                onPressed: (_generating || charCount == 0)
                                    ? null
                                    : _handleGenerate,
                                style: FilledButton.styleFrom(
                                  backgroundColor: c.accent,
                                  foregroundColor: c.onAccent,
                                  disabledBackgroundColor:
                                      c.accent.withAlpha(115),
                                  disabledForegroundColor:
                                      c.onAccent.withAlpha(200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_generating) ...[
                                      SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: c.onAccent,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        state.t('fun_generating_btn'),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ] else ...[
                                      Icon(
                                        Icons.volume_up_rounded,
                                        size: 17,
                                        color: c.onAccent,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        state.t('fun_generate_btn'),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                  final playerCard = Container(
                    padding: EdgeInsets.all(isWide ? 20 : 16),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.line),
                    ),
                    child: clip == null
                        ? _buildEmptyPlayerState(context, state, c)
                        : _buildActivePlayer(
                            context,
                            state,
                            c,
                            clip,
                            effectiveDur,
                            progressRatio,
                          ),
                  );

                  if (useTwoPane && !foldInfo.isTabletopPosture) {
                    return FoldableTwoPane(
                      twoPaneMinWidth: 920,
                      firstPaneRatio: 0.56,
                      flatGap: 20,
                      firstPane: composerCard,
                      secondPane: playerCard,
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      composerCard,
                      const SizedBox(height: 20),
                      playerCard,
                    ],
                  );
                }),
              ],
            );

    if (foldInfo.isTabletopPosture) {
      final composerOnly = Container(
        padding: EdgeInsets.all(isWide ? 20 : 16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              state.t('fun_input_label'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _textCtrl,
              focusNode: _textFocus,
              enabled: !_generating,
              minLines: 4,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              onChanged: _handleTextChanged,
              style: TextStyle(fontSize: 15.5, height: 1.75, color: c.ink),
              decoration: InputDecoration(
                hintText: state.t('fun_input_placeholder'),
                hintStyle: TextStyle(
                  fontSize: 14.5,
                  color: c.muted.withAlpha(190),
                ),
                filled: true,
                fillColor: c.field,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.line),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FilledButton.icon(
                  onPressed:
                      (_generating || charCount == 0) ? null : _handleGenerate,
                  icon: const Icon(Icons.volume_up_rounded, size: 17),
                  label: Text(
                    _generating
                        ? state.t('fun_generating_btn')
                        : state.t('fun_generate_btn'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

      final deckOnly = Container(
        padding: EdgeInsets.all(isWide ? 20 : 16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.line),
        ),
        child: clip == null
            ? _buildEmptyPlayerState(context, state, c)
            : _buildActivePlayer(
                context,
                state,
                c,
                clip,
                effectiveDur,
                progressRatio,
              ),
      );

      return FoldableTwoPane(
        firstPaneTopAlign: false,
        firstPane: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: composerOnly,
        ),
        secondPane: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: deckOnly,
        ),
      );
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        isWide ? 24 : foldInfo.isCompactCover ? 10 : 16,
        isWide ? 28 : 20,
        isWide ? 24 : foldInfo.isCompactCover ? 10 : 16,
        40,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: useTwoPane ? 1160 : 768),
            child: studioBody,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyPlayerState(
    BuildContext context,
    AppState state,
    AppColors c,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (context, _) {
              final pulseAlpha = _generating
                  ? (95 + (_pulseCtrl.value * 120)).round()
                  : 32;
              return SizedBox(
                height: 44,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: _idleBars.map((amp) {
                    return Container(
                      width: 3.5,
                      height: math.max(6, amp * 38),
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: (_generating ? c.accent : c.ink)
                            .withAlpha(pulseAlpha),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            _generating
                ? state.t('fun_generating_btn')
                : state.t('fun_player_empty_title'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(
              state.t('fun_player_empty_desc'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: c.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePlayer(
    BuildContext context,
    AppState state,
    AppColors c,
    KhmerTtsAudioResult clip,
    double effectiveDur,
    double progressRatio,
  ) {
    final extLabel = getAudioExtensionFromMime(clip.mimeType).toUpperCase();
    final voiceLabel = clip.voice == KhmerVoiceGender.man
        ? state.t('fun_voice_man')
        : state.t('fun_voice_woman');
    final emerald =
        context.isDarkMode ? const Color(0xFF34D399) : const Color(0xFF059669);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Clip Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.t('fun_player_title'),
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$voiceLabel · ${formatAudioTime(effectiveDur)} · $extLabel · ${formatAudioFileSize(clip.bytes.length)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: c.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _handleDiscardClip,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: c.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 15, color: c.muted),
                    const SizedBox(width: 5),
                    Text(
                      state.t('fun_discard_clip'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: c.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Interactive Decoded Waveform Scrubber
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: c.field,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.line),
          ),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final trackWidth = constraints.maxWidth;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) {
                      if (trackWidth > 0) {
                        unawaited(_seekToRatio(details.localPosition.dx / trackWidth));
                      }
                    },
                    onHorizontalDragUpdate: (details) {
                      if (trackWidth > 0) {
                        unawaited(_seekToRatio(details.localPosition.dx / trackWidth));
                      }
                    },
                    child: SizedBox(
                      height: 60,
                      width: double.infinity,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: List.generate(clip.waveform.length, (idx) {
                          final amp = clip.waveform[idx];
                          final barPos = (idx + 0.5) / clip.waveform.length;
                          final active = barPos <= progressRatio;
                          final barHeight = math.max(8.0, amp * 54.0);
                          return Expanded(
                            child: Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 90),
                                width: 3.0,
                                height: barHeight,
                                decoration: BoxDecoration(
                                  color: active
                                      ? c.accent
                                      : c.ink.withAlpha(48),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatAudioTime(_currentSeconds),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    formatAudioTime(effectiveDur),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Playback Transport Bar
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Play / Pause circle button
                Tooltip(
                  message:
                      _isPlaying ? state.t('fun_pause') : state.t('fun_play'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: _togglePlayPause,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 24,
                        color: c.onAccent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Replay button
                Tooltip(
                  message: state.t('fun_replay'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: _handleReplay,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: c.line),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.replay_rounded,
                        size: 19,
                        color: c.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Mute / Unmute button
                Tooltip(
                  message:
                      _isMuted ? state.t('fun_unmute') : state.t('fun_mute'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: _toggleMute,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: c.line),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        _isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        size: 19,
                        color: _isMuted ? c.muted : c.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Playback speed selector
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: c.field,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: c.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: _playbackRates.map((rate) {
                  final active = (_playbackRate - rate).abs() < 0.01;
                  final label = rate == 1.0 ? '1×' : '$rate×';
                  return _SegmentedOption(
                    label: label,
                    selected: active,
                    compact: true,
                    onTap: () => unawaited(_setPlaybackRate(rate)),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        Divider(color: c.line, height: 1),
        const SizedBox(height: 16),

        // Download & Native Share Audio buttons
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: _savingFile ? null : _handleDownload,
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              icon: _savingFile
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.onAccent,
                      ),
                    )
                  : const Icon(Icons.download_rounded, size: 17),
              label: Text(
                state.t('fun_download'),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _handleNativeShareAudio,
              style: OutlinedButton.styleFrom(
                backgroundColor: c.field,
                foregroundColor: c.ink,
                side: BorderSide(color: c.line),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              icon: const Icon(Icons.share_outlined, size: 17),
              label: Text(
                state.t('fun_share_audio'),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Share to Social Media
        Text(
          state.t('fun_share_social_label'),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: c.muted,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SocialShareButton(
              iconWidget: TelegramSocialIcon(size: 15, color: c.ink),
              label: 'Telegram',
              onTap: () => unawaited(_openSocialShare(VoiceSharePlatform.telegram)),
            ),
            _SocialShareButton(
              iconWidget: FacebookSocialIcon(size: 15, color: c.ink),
              label: 'Facebook',
              onTap: () => unawaited(_openSocialShare(VoiceSharePlatform.facebook)),
            ),
            _SocialShareButton(
              iconWidget: XSocialIcon(size: 14, color: c.ink),
              label: 'X',
              onTap: () => unawaited(_openSocialShare(VoiceSharePlatform.x)),
            ),
            _SocialShareButton(
              iconWidget: LinkedInSocialIcon(size: 15, color: c.ink),
              label: 'LinkedIn',
              onTap: () => unawaited(_openSocialShare(VoiceSharePlatform.linkedin)),
            ),
            _SocialShareButton(
              icon: _copiedLink ? Icons.check_rounded : Icons.copy_rounded,
              iconColor: _copiedLink ? emerald : null,
              label: state.t('fun_copy_link'),
              onTap: () => unawaited(_handleCopyLink()),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          state.t('fun_share_hint'),
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: c.muted,
          ),
        ),
      ],
    );
  }
}

class _SegmentedOption extends StatelessWidget {
  const _SegmentedOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.disabled = false,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool disabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: disabled ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? c.onAccent : c.muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _SocialShareButton extends StatelessWidget {
  const _SocialShareButton({
    this.icon,
    this.iconWidget,
    required this.label,
    required this.onTap,
    this.iconColor,
  }) : assert(icon != null || iconWidget != null);

  final IconData? icon;
  final Widget? iconWidget;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget ?? Icon(icon!, size: 15, color: iconColor ?? c.ink),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
