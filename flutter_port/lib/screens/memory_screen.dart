import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/memory_utils.dart';
import '../widgets/ai_assistant_icon.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  MemorySettings _settings = kDefaultMemorySettings;
  MemorySettings _initialSettings = kDefaultMemorySettings;
  MemoryProfile _profile = const MemoryProfile();
  MemoryStats _stats = const MemoryStats();

  late final TextEditingController _retainController;

  bool _loading = false;
  String? _loadError;
  bool _loadErrorAuth = false;

  bool _saving = false;
  String? _saveError;

  bool _forgetting = false;
  String? _forgetError;

  int _requestId = 0;
  String? _lastLoadedUserKey;
  int _lastRecoveryCount = 0;
  bool _didInitDeps = false;

  @override
  void initState() {
    super.initState();
    _retainController = TextEditingController(
      text: kDefaultMemorySettings.retainDays.toString(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.appState;
    final signedIn = state.isAuthenticated && !state.mustChangePassword;
    final userKey = signedIn ? (state.user?.userId ?? state.user?.name ?? 'user') : null;

    if (!_didInitDeps) {
      _didInitDeps = true;
      _lastRecoveryCount = state.onlineRecoveryCount;
      _lastLoadedUserKey = userKey;
      if (signedIn) {
        unawaited(_loadAll());
      }
      return;
    }

    if (userKey != _lastLoadedUserKey) {
      _lastLoadedUserKey = userKey;
      if (!signedIn) {
        _requestId += 1;
        setState(() {
          _loading = false;
          _loadError = null;
          _loadErrorAuth = false;
          _saveError = null;
          _forgetError = null;
          _settings = kDefaultMemorySettings;
          _initialSettings = kDefaultMemorySettings;
          _retainController.text = kDefaultMemorySettings.retainDays.toString();
          _profile = const MemoryProfile();
          _stats = const MemoryStats();
        });
      } else {
        unawaited(_loadAll());
      }
    }

    if (state.onlineRecoveryCount != _lastRecoveryCount) {
      _lastRecoveryCount = state.onlineRecoveryCount;
      if (signedIn && _loadError != null && !_loading) {
        unawaited(_loadAll());
      }
    }
  }

  @override
  void dispose() {
    _retainController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final reqId = ++_requestId;
    final state = context.appState;
    setState(() {
      _loading = true;
      _loadError = null;
      _loadErrorAuth = false;
      _saveError = null;
      _forgetError = null;
    });

    try {
      final results = await Future.wait<Object>([
        MemoryRepository.getSettings(),
        MemoryRepository.getProfile(),
        MemoryRepository.getStats(),
      ]);
      if (!mounted || reqId != _requestId) return;
      final nextSettings = results[0] as MemorySettings;
      final nextProfile = results[1] as MemoryProfile;
      final nextStats = results[2] as MemoryStats;
      setState(() {
        _settings = nextSettings;
        _initialSettings = nextSettings;
        _retainController.text = nextSettings.retainDays.toString();
        _profile = nextProfile;
        _stats = nextStats;
        _loading = false;
      });
    } catch (err) {
      if (!mounted || reqId != _requestId) return;
      final isAuthErr = err is ApiException && err.statusCode == 401;
      final msg = err is ApiException
          ? err.message.trim()
          : err.toString().trim();
      setState(() {
        _loadErrorAuth = isAuthErr;
        _loadError = msg.isNotEmpty ? msg : state.t('memory_load_error');
        _loading = false;
      });
    }
  }

  Future<void> _handleSaveSettings() async {
    final state = context.appState;
    final dirty = isMemorySettingsDirty(_settings, _initialSettings);
    if (_saving || _loading || !dirty) return;

    final normalized = _settings.copyWith(
      personalizationStrength:
          clampPersonalizationStrength(_settings.personalizationStrength),
      retainDays: clampRetainDays(_settings.retainDays),
    );

    setState(() {
      _saving = true;
      _saveError = null;
    });

    try {
      final updated = await MemoryRepository.updateSettings(normalized);
      if (!mounted) return;
      setState(() {
        _settings = updated;
        _initialSettings = updated;
        _retainController.text = updated.retainDays.toString();
        _saving = false;
      });
      state.showToast(state.t('memory_saved_toast'), type: ToastType.success);
    } catch (err) {
      if (!mounted) return;
      final msg = err is ApiException
          ? err.message.trim()
          : err.toString().trim();
      setState(() {
        _saveError = msg.isNotEmpty ? msg : state.t('memory_save_error');
        _saving = false;
      });
    }
  }

  void _handleDiscard() {
    setState(() {
      _settings = _initialSettings;
      _retainController.text = _initialSettings.retainDays.toString();
      _saveError = null;
    });
  }

  Future<void> _confirmForgetProfile() async {
    if (_forgetting) return;
    final c = context.colors;
    final state = context.appState;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.line),
          ),
          title: Text(
            state.t('memory_forget_confirm_title'),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          content: Text(
            state.t('memory_forget_confirm_desc'),
            style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(state.t('cancel'), style: TextStyle(color: c.muted)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(state.t('memory_forget_confirm_action')),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _forgetting = true;
      _forgetError = null;
    });

    try {
      await MemoryRepository.resetProfile();
      if (!mounted) return;
      state.showToast(state.t('memory_forget_success'), type: ToastType.success);

      try {
        final results = await Future.wait<Object>([
          MemoryRepository.getProfile(),
          MemoryRepository.getStats(),
        ]);
        if (!mounted) return;
        setState(() {
          _profile = results[0] as MemoryProfile;
          _stats = results[1] as MemoryStats;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _profile = const MemoryProfile();
          _stats = _stats.copyWith(
            hasLongTermProfile: false,
            learnedKeywordsCount: 0,
            profileVersion: 0,
          );
        });
      }
    } catch (err) {
      if (!mounted) return;
      final msg = err is ApiException
          ? err.message.trim()
          : err.toString().trim();
      setState(() {
        _forgetError = msg.isNotEmpty ? msg : state.t('memory_forget_error');
      });
    } finally {
      if (mounted) {
        setState(() => _forgetting = false);
      }
    }
  }

  void _onRetainTextChanged(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed != null && parsed >= 1 && parsed <= 365) {
      setState(() {
        _settings = _settings.copyWith(retainDays: parsed);
      });
    }
  }

  void _commitRetainText() {
    final parsed = int.tryParse(_retainController.text.trim());
    final clamped = clampRetainDays(parsed ?? _settings.retainDays);
    _retainController.text = clamped.toString();
    setState(() {
      _settings = _settings.copyWith(retainDays: clamped);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final isSignedIn = state.isAuthenticated && !state.mustChangePassword;
    final isWide = MediaQuery.of(context).size.width >= 960;

    final isDirty = isMemorySettingsDirty(_settings, _initialSettings);
    final rankedKeywords = toRankedMemoryWeights(_profile.interestKeywords, limit: 10);
    final rankedSources = toRankedMemoryWeights(_profile.sourceAffinity, limit: 8);
    final rankedCategories = toRankedMemoryWeights(_profile.categoryWeights, limit: 8);
    final rankedTime = toRankedMemoryWeights(_profile.timePreference, limit: 6);
    final hasAnyLearnedSignals = _profile.hasProfile ||
        rankedKeywords.isNotEmpty ||
        rankedSources.isNotEmpty ||
        rankedCategories.isNotEmpty ||
        rankedTime.isNotEmpty;

    final strengthPct =
        (clampPersonalizationStrength(_settings.personalizationStrength) * 100)
            .round();
    final strengthLabel = strengthPct <= 25
        ? state.t('memory_strength_low')
        : strengthPct <= 70
            ? state.t('memory_strength_balanced')
            : state.t('memory_strength_high');

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isWide ? 32 : 16,
        26,
        isWide ? 32 : 16,
        56,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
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
                              border: Border.all(
                                color: c.accent.withAlpha(70),
                              ),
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
                                  state.t('memory_page_title'),
                                  style: TextStyle(
                                    fontSize: isWide ? 28 : 23,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.4,
                                    color: c.ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  state.t('memory_page_subtitle'),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.5,
                                    color: c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSignedIn)
                      OutlinedButton.icon(
                        onPressed:
                            (_loading || _saving || _forgetting) ? null : _loadAll,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.ink,
                          side: BorderSide(color: c.line),
                          backgroundColor: c.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        icon: _loading
                            ? SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: c.ink,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 16),
                        label: Text(
                          state.t('memory_refresh'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              if (!isSignedIn)
                _SignedOutGate(
                  title: state.t('memory_signin_title'),
                  description: state.t('memory_signin_desc'),
                  ctaLabel: state.t('memory_signin_cta'),
                  onSignIn: () =>
                      state.openAuthDialog(mode: AuthDialogMode.signIn),
                )
              else if (_loading)
                _MemoryLoadingSkeleton()
              else if (_loadError != null)
                _MemoryLoadErrorCard(
                  error: _loadError!,
                  showSignIn: _loadErrorAuth,
                  retryLabel: state.t('retry'),
                  signInLabel: state.t('sign_in'),
                  onRetry: _loadAll,
                  onSignIn: () =>
                      state.openAuthDialog(mode: AuthDialogMode.signIn),
                )
              else ...[
                // 30-day activity stats strip
                _MemoryStatsStrip(
                  stats: _stats,
                  profileVersion:
                      _stats.profileVersion > 0 ? _stats.profileVersion : _profile.version,
                  state: state,
                ),
                const SizedBox(height: 24),

                // Main workspace: Settings + Learned Profile
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 7,
                        child: _buildSettingsCard(
                          c,
                          state,
                          isDirty: isDirty,
                          strengthPct: strengthPct,
                          strengthLabel: strengthLabel,
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 5,
                        child: _buildProfileCard(
                          c,
                          state,
                          hasAnyLearnedSignals: hasAnyLearnedSignals,
                          rankedKeywords: rankedKeywords,
                          rankedSources: rankedSources,
                          rankedCategories: rankedCategories,
                          rankedTime: rankedTime,
                        ),
                      ),
                    ],
                  )
                else ...[
                  _buildSettingsCard(
                    c,
                    state,
                    isDirty: isDirty,
                    strengthPct: strengthPct,
                    strengthLabel: strengthLabel,
                  ),
                  const SizedBox(height: 20),
                  _buildProfileCard(
                    c,
                    state,
                    hasAnyLearnedSignals: hasAnyLearnedSignals,
                    rankedKeywords: rankedKeywords,
                    rankedSources: rankedSources,
                    rankedCategories: rankedCategories,
                    rankedTime: rankedTime,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsCard(
    AppColors c,
    AppState state, {
    required bool isDirty,
    required int strengthPct,
    required String strengthLabel,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.t('memory_settings_heading'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  state.t('memory_settings_desc'),
                  style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.4),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_saveError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: c.danger.withAlpha(18),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.danger.withAlpha(90)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded,
                            size: 17, color: c.danger),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _saveError!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.danger,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Memory Enabled Toggle
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.t('memory_enabled_label'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              state.t('memory_enabled_desc'),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.muted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Switch.adaptive(
                        value: _settings.memoryEnabled,
                        activeTrackColor: c.accent,
                        onChanged: _saving
                            ? null
                            : (val) => setState(() {
                                  _settings =
                                      _settings.copyWith(memoryEnabled: val);
                                }),
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: c.line),

                // Personalization Strength Slider
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.t('memory_strength_label'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${formatStrengthPercent(_settings.personalizationStrength)} · $strengthLabel',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        state.t('memory_strength_desc'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: c.accent,
                          inactiveTrackColor: c.line,
                          thumbColor: c.accent,
                          overlayColor: c.accent.withAlpha(24),
                        ),
                        child: Slider(
                          min: 0,
                          max: 100,
                          divisions: 20,
                          value: strengthPct.toDouble(),
                          onChanged: _saving
                              ? null
                              : (val) => setState(() {
                                    _settings = _settings.copyWith(
                                      personalizationStrength:
                                          clampPersonalizationStrength(
                                        val / 100.0,
                                      ),
                                    );
                                  }),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('0%',
                              style: TextStyle(fontSize: 11, color: c.muted)),
                          Text('50%',
                              style: TextStyle(fontSize: 11, color: c.muted)),
                          Text('100%',
                              style: TextStyle(fontSize: 11, color: c.muted)),
                        ],
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: c.line),

                // Retention Days
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.t('memory_retain_label'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${_settings.retainDays} ${state.t('memory_retain_days_unit')}',
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        state.t('memory_retain_desc'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.line),
                            ),
                            child: Wrap(
                              spacing: 4,
                              children: kRetentionPresetDays.map((days) {
                                final active = _settings.retainDays == days;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(7),
                                  onTap: _saving
                                      ? null
                                      : () {
                                          setState(() {
                                            _settings = _settings.copyWith(
                                                retainDays: days);
                                            _retainController.text =
                                                days.toString();
                                          });
                                        },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? c.accent
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Text(
                                      state.t('memory_retain_preset',
                                          {'days': days}),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: active ? c.onAccent : c.muted,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 82,
                                height: 38,
                                child: TextField(
                                  controller: _retainController,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.number,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.ink,
                                  ),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: c.surface,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide(color: c.line),
                                    ),
                                  ),
                                  onChanged: _onRetainTextChanged,
                                  onEditingComplete: _commitRetainText,
                                  onSubmitted: (_) => _commitRetainText(),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                state.t('memory_retain_days_unit'),
                                style:
                                    TextStyle(fontSize: 12.5, color: c.muted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: c.line),

                // Cross-session Toggle
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.t('memory_cross_session_label'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              state.t('memory_cross_session_desc'),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.muted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Switch.adaptive(
                        value: _settings.allowCrossSession,
                        activeTrackColor: c.accent,
                        onChanged: _saving
                            ? null
                            : (val) => setState(() {
                                  _settings = _settings.copyWith(
                                    allowCrossSession: val,
                                  );
                                }),
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: c.line),

                // Explicit Interests Tag Editor
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: _MemoryTagEditor(
                    label: state.t('memory_interests_label'),
                    description: state.t('memory_interests_desc'),
                    placeholder: state.t('memory_interests_placeholder'),
                    items: _settings.explicitInterests,
                    disabled: _saving,
                    blockedTone: false,
                    addLabel: state.t('memory_add_btn'),
                    duplicateBuilder: (tag) =>
                        state.t('memory_tag_duplicate', {'tag': tag}),
                    limitMessage: state.t('memory_tag_limit'),
                    onChanged: (next) => setState(() {
                      _settings =
                          _settings.copyWith(explicitInterests: next);
                    }),
                  ),
                ),

                Divider(height: 1, color: c.line),

                // Blocked Topics Tag Editor
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: _MemoryTagEditor(
                    label: state.t('memory_blocked_label'),
                    description: state.t('memory_blocked_desc'),
                    placeholder: state.t('memory_blocked_placeholder'),
                    items: _settings.blockedTopics,
                    disabled: _saving,
                    blockedTone: true,
                    addLabel: state.t('memory_add_btn'),
                    duplicateBuilder: (tag) =>
                        state.t('memory_tag_duplicate', {'tag': tag}),
                    limitMessage: state.t('memory_tag_limit'),
                    onChanged: (next) => setState(() {
                      _settings = _settings.copyWith(blockedTopics: next);
                    }),
                  ),
                ),
              ],
            ),
          ),

          // Footer Actions
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 8,
              children: [
                if (isDirty)
                  TextButton.icon(
                    onPressed: _saving ? null : _handleDiscard,
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: Text(state.t('memory_discard_btn')),
                    style: TextButton.styleFrom(
                      foregroundColor: c.muted,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                  ),
                FilledButton.icon(
                  onPressed:
                      (_saving || !isDirty) ? null : _handleSaveSettings,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    disabledBackgroundColor: c.accent.withAlpha(90),
                    disabledForegroundColor: c.onAccent.withAlpha(200),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  icon: _saving
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.onAccent,
                          ),
                        )
                      : const Icon(Icons.save_outlined, size: 16),
                  label: Text(
                    _saving
                        ? state.t('memory_saving_btn')
                        : state.t('memory_save_btn'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(
    AppColors c,
    AppState state, {
    required bool hasAnyLearnedSignals,
    required List<RankedMemoryEntry> rankedKeywords,
    required List<RankedMemoryEntry> rankedSources,
    required List<RankedMemoryEntry> rankedCategories,
    required List<RankedMemoryEntry> rankedTime,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.t('memory_profile_heading'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                    ),
                    if (_profile.hasProfile && _profile.version > 0)
                      Text(
                        'v${_profile.version}',
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: AppTheme.monoFontFamily,
                          fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                          color: c.muted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  state.t('memory_profile_desc'),
                  style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.4),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: !hasAnyLearnedSignals
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.t('memory_profile_empty_title'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        state.t('memory_profile_empty_desc'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.muted,
                          height: 1.5,
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _WeightedSignalList(
                        title: state.t('memory_profile_keywords'),
                        entries: rankedKeywords,
                        emptyText: state.t('memory_profile_section_empty'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Divider(height: 1, color: c.line),
                      ),
                      _WeightedSignalList(
                        title: state.t('memory_profile_sources'),
                        entries: rankedSources,
                        emptyText: state.t('memory_profile_section_empty'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Divider(height: 1, color: c.line),
                      ),
                      _WeightedSignalList(
                        title: state.t('memory_profile_categories'),
                        entries: rankedCategories,
                        emptyText: state.t('memory_profile_section_empty'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Divider(height: 1, color: c.line),
                      ),
                      _WeightedSignalList(
                        title: state.t('memory_profile_time'),
                        entries: rankedTime,
                        emptyText: state.t('memory_profile_section_empty'),
                      ),
                    ],
                  ),
          ),

          // Forget Me Danger Footer
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.t('memory_forget_heading'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  state.t('memory_forget_desc'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.muted,
                    height: 1.45,
                  ),
                ),
                if (_forgetError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _forgetError!,
                    style: TextStyle(fontSize: 12.5, color: c.danger),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _forgetting ? null : _confirmForgetProfile,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.danger,
                    backgroundColor: c.surface,
                    side: BorderSide(color: c.danger.withAlpha(110)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  icon: _forgetting
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: c.danger,
                          ),
                        )
                      : const Icon(Icons.delete_outline_rounded, size: 16),
                  label: Text(
                    _forgetting
                        ? state.t('memory_forgetting_btn')
                        : state.t('memory_forget_btn'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemoryStatsStrip extends StatelessWidget {
  const _MemoryStatsStrip({
    required this.stats,
    required this.profileVersion,
    required this.state,
  });

  final MemoryStats stats;
  final int profileVersion;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final profileText = stats.hasLongTermProfile
        ? state.t('memory_stats_profile_active', {
            'version': profileVersion > 0 ? profileVersion : 1,
          })
        : state.t('memory_stats_profile_none');

    final items = [
      (
        label: state.t('memory_stats_clicks'),
        value: stats.clicksLast30Days.toString(),
        isTextValue: false,
      ),
      (
        label: state.t('memory_stats_searches'),
        value: stats.searchesLast30Days.toString(),
        isTextValue: false,
      ),
      (
        label: state.t('memory_stats_keywords'),
        value: stats.learnedKeywordsCount.toString(),
        isTextValue: false,
      ),
      (
        label: state.t('memory_stats_profile'),
        value: profileText,
        isTextValue: true,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isRow = constraints.maxWidth >= 680;
        if (isRow) {
          return Container(
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.line),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) VerticalDivider(width: 1, color: c.line),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              items[i].label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: c.muted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              items[i].value,
                              style: TextStyle(
                                fontSize: items[i].isTextValue ? 15 : 24,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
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
          );
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.0,
          ),
          itemBuilder: (_, i) {
            final item = items[i];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: c.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: item.isTextValue ? 14 : 21,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _MemoryTagEditor extends StatefulWidget {
  const _MemoryTagEditor({
    required this.label,
    required this.description,
    required this.placeholder,
    required this.items,
    required this.disabled,
    required this.blockedTone,
    required this.addLabel,
    required this.duplicateBuilder,
    required this.limitMessage,
    required this.onChanged,
  });

  final String label;
  final String description;
  final String placeholder;
  final List<String> items;
  final bool disabled;
  final bool blockedTone;
  final String addLabel;
  final String Function(String tag) duplicateBuilder;
  final String limitMessage;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_MemoryTagEditor> createState() => _MemoryTagEditorState();
}

class _MemoryTagEditorState extends State<_MemoryTagEditor> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addCurrent() {
    final raw = _controller.text;
    final res = addMemoryTag(widget.items, raw);
    if (!res.added) {
      setState(() {
        if (res.error == MemoryTagAddError.duplicate) {
          _error = widget.duplicateBuilder(normalizeMemoryTag(raw));
        } else if (res.error == MemoryTagAddError.limit) {
          _error = widget.limitMessage;
        } else {
          _error = null;
        }
      });
      return;
    }
    _controller.clear();
    setState(() => _error = null);
    widget.onChanged(res.list);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: c.ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          widget.description,
          style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.45),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                enabled: !widget.disabled,
                style: TextStyle(fontSize: 13.5, color: c.ink),
                decoration: InputDecoration(
                  hintText: widget.placeholder,
                  filled: true,
                  fillColor: c.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _addCurrent(),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: widget.disabled ? null : _addCurrent,
              style: OutlinedButton.styleFrom(
                foregroundColor: c.ink,
                backgroundColor: c.surface,
                side: BorderSide(color: c.line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              child: Text(
                widget.addLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(
            _error!,
            style: TextStyle(fontSize: 12, color: c.danger),
          ),
        ],
        if (widget.items.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.items.map((tag) {
              final bg = widget.blockedTone
                  ? c.danger.withAlpha(20)
                  : c.surface;
              final border = widget.blockedTone
                  ? c.danger.withAlpha(90)
                  : c.line;
              final fg = widget.blockedTone ? c.danger : c.ink;

              return Container(
                padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tag,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: fg,
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: widget.disabled
                          ? null
                          : () => widget.onChanged(
                                removeMemoryTag(widget.items, tag),
                              ),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(Icons.close_rounded, size: 14, color: fg),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _WeightedSignalList extends StatelessWidget {
  const _WeightedSignalList({
    required this.title,
    required this.entries,
    required this.emptyText,
  });

  final String title;
  final List<RankedMemoryEntry> entries;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: c.ink,
          ),
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          Text(
            emptyText,
            style: TextStyle(fontSize: 12.5, color: c.muted),
          )
        else
          Column(
            children: entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: c.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatWeightLabel(entry.weight),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontFamily: AppTheme.monoFontFamily,
                            fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (entry.percent / 100.0).clamp(0.04, 1.0),
                        minHeight: 5,
                        backgroundColor: c.line.withAlpha(140),
                        valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _SignedOutGate extends StatelessWidget {
  const _SignedOutGate({
    required this.title,
    required this.description,
    required this.ctaLabel,
    required this.onSignIn,
  });

  final String title;
  final String description;
  final String ctaLabel;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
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
                  border: Border.all(color: c.accent.withAlpha(70)),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.lock_outline_rounded, size: 22, color: c.accent),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: c.muted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: onSignIn,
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
                  ctaLabel,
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
    );
  }
}

class _MemoryLoadingSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 88,
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.line),
          ),
          alignment: Alignment.center,
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: c.accent),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          height: 280,
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.line),
          ),
        ),
      ],
    );
  }
}

class _MemoryLoadErrorCard extends StatelessWidget {
  const _MemoryLoadErrorCard({
    required this.error,
    required this.showSignIn,
    required this.retryLabel,
    required this.signInLabel,
    required this.onRetry,
    required this.onSignIn,
  });

  final String error;
  final bool showSignIn;
  final String retryLabel;
  final String signInLabel;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c.danger.withAlpha(16),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.danger.withAlpha(80)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, size: 20, color: c.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    error,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: c.danger,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 15),
                  label: Text(retryLabel),
                ),
                if (showSignIn)
                  OutlinedButton(
                    onPressed: onSignIn,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.ink,
                      backgroundColor: c.surface,
                      side: BorderSide(color: c.line),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(signInLabel),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
