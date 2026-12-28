import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/bot_status_utils.dart';
import 'ai_assistant_icon.dart';
import 'animations.dart';
import 'pill_button.dart';
import 'status_views.dart';

const int _maxPromptChars = 2000;

const Set<String> _allowedTelegramHosts = {
  't.me',
  'telegram.me',
  'telegram.dog',
  'bot.releasetoday.online',
};

class _SlotMeta {
  const _SlotMeta({
    required this.slot,
    required this.labelKey,
    required this.hoursKey,
    required this.templateKeys,
    required this.icon,
  });

  final TimeOfDaySlot slot;
  final String labelKey;
  final String hoursKey;
  final List<String> templateKeys;
  final IconData icon;
}

const List<_SlotMeta> _slotConfigs = [
  _SlotMeta(
    slot: TimeOfDaySlot.morning,
    labelKey: 'assistant_slot_morning',
    hoursKey: 'assistant_slot_morning_hours',
    templateKeys: ['assistant_tpl_morning_1', 'assistant_tpl_morning_2'],
    icon: Icons.wb_twilight_rounded,
  ),
  _SlotMeta(
    slot: TimeOfDaySlot.afternoon,
    labelKey: 'assistant_slot_afternoon',
    hoursKey: 'assistant_slot_afternoon_hours',
    templateKeys: ['assistant_tpl_afternoon_1', 'assistant_tpl_afternoon_2'],
    icon: Icons.wb_sunny_outlined,
  ),
  _SlotMeta(
    slot: TimeOfDaySlot.evening,
    labelKey: 'assistant_slot_evening',
    hoursKey: 'assistant_slot_evening_hours',
    templateKeys: ['assistant_tpl_evening_1', 'assistant_tpl_evening_2'],
    icon: Icons.nights_stay_outlined,
  ),
  _SlotMeta(
    slot: TimeOfDaySlot.night,
    labelKey: 'assistant_slot_night',
    hoursKey: 'assistant_slot_night_hours',
    templateKeys: ['assistant_tpl_night_1', 'assistant_tpl_night_2'],
    icon: Icons.bedtime_outlined,
  ),
];

enum _StatusCheckMode { initial, refresh, auto, manual }

class MyAssistantPanel extends StatefulWidget {
  const MyAssistantPanel({
    super.key,
    required this.onRunInNewsSearch,
    this.onServiceUnavailableChange,
  });

  final void Function(String promptText) onRunInNewsSearch;
  final ValueChanged<bool>? onServiceUnavailableChange;

  @override
  State<MyAssistantPanel> createState() => _MyAssistantPanelState();
}

class _MyAssistantPanelState extends State<MyAssistantPanel>
    with WidgetsBindingObserver {
  // Telegram Bot status state (GET /v1/status)
  BotStatusData? _botStatus;
  bool _isCheckingStatus = true;
  String? _statusError;
  bool _isJoining = false;
  bool _isLeaving = false;
  bool _confirmLeave = false;
  String? _pendingJoinUrl;

  // User Prompts state (loaded once joined == true)
  Map<TimeOfDaySlot, UserPromptItem?> _savedSlots = createEmptyPromptSlots();
  late final Map<TimeOfDaySlot, TextEditingController> _controllers = {
    for (final slot in TimeOfDaySlot.values) slot: TextEditingController(),
  };
  final Map<TimeOfDaySlot, bool> _draftActive = {
    for (final slot in TimeOfDaySlot.values) slot: true,
  };
  TimeOfDaySlot? _currentWindowSlot;
  String _resolvedTimezone = 'Asia/Phnom_Penh';
  bool _isLoadingPrompts = false;
  String? _promptsError;

  bool _isRefreshing = false;
  TimeOfDaySlot? _savingSlot;
  bool _isBatchSaving = false;
  TimeOfDaySlot? _deletingSlot;
  TimeOfDaySlot? _confirmDeleteSlot;
  TimeOfDaySlot? _togglingSlot;
  final Map<TimeOfDaySlot, String> _slotErrors = {};

  int _statusSeq = 0;
  int _promptsSeq = 0;
  DateTime? _lastAutoCheck;
  int _lastRecoveryCount = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkBotStatus(_StatusCheckMode.initial));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final recoveryCount = context.appState.onlineRecoveryCount;
    if (_lastRecoveryCount == -1) {
      _lastRecoveryCount = recoveryCount;
      return;
    }
    if (recoveryCount != _lastRecoveryCount) {
      _lastRecoveryCount = recoveryCount;
      if (_statusError != null && !_isCheckingStatus) {
        unawaited(_checkBotStatus(_StatusCheckMode.initial));
      } else if ((_botStatus?.joined ?? false) && _promptsError != null) {
        unawaited(_loadPrompts());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _pendingJoinUrl != null &&
        !(_botStatus?.joined ?? false)) {
      final now = DateTime.now();
      if (_lastAutoCheck != null &&
          now.difference(_lastAutoCheck!) < const Duration(seconds: 2)) {
        return;
      }
      _lastAutoCheck = now;
      unawaited(_checkBotStatus(_StatusCheckMode.auto));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final ctrl in _controllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Uri? _parseSafeTelegramUri(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return null;
    if (!_allowedTelegramHosts.contains(uri.host.toLowerCase())) return null;
    return uri;
  }

  Future<bool> _openTelegramExternally(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  bool _isSlotDirty(TimeOfDaySlot slot) {
    final saved = _savedSlots[slot];
    final draftTrimmed = _controllers[slot]!.text.trim();
    final isActive = _draftActive[slot] ?? true;
    if (saved == null) {
      return draftTrimmed.isNotEmpty;
    }
    return draftTrimmed != saved.prompt.trim() || isActive != saved.isActive;
  }

  void _syncDraftsFromSlots(Map<TimeOfDaySlot, UserPromptItem?> slots) {
    for (final slot in TimeOfDaySlot.values) {
      final item = slots[slot];
      _controllers[slot]!.text = item?.prompt ?? '';
      _draftActive[slot] = item?.isActive ?? true;
    }
    _slotErrors.clear();
  }

  Future<void> _loadPrompts({bool silent = false}) async {
    final seq = ++_promptsSeq;
    final state = context.appStateRead;
    if (!silent) {
      setState(() {
        _isLoadingPrompts = true;
        _promptsError = null;
      });
    } else {
      setState(() {
        _promptsError = null;
      });
    }

    try {
      final listFuture = UserPromptsRepository.list();
      final currentFuture = UserPromptsRepository.getCurrent()
          .then<CurrentUserPromptData?>((v) => v)
          .catchError((_) => null);

      final listData = await listFuture;
      final currentData = await currentFuture;
      if (!mounted || seq != _promptsSeq) return;

      setState(() {
        _savedSlots = listData.slots;
        _syncDraftsFromSlots(listData.slots);
        if (currentData != null) {
          _currentWindowSlot = currentData.timeOfDay;
          _resolvedTimezone = currentData.timezone;
        }
        _isLoadingPrompts = false;
      });
    } catch (e) {
      if (!mounted || seq != _promptsSeq) return;
      final msg = e.toString().trim();
      setState(() {
        _promptsError = msg.isNotEmpty ? msg : state.t('assistant_load_error');
        _isLoadingPrompts = false;
      });
    }
  }

  Future<BotStatusData?> _checkBotStatus(_StatusCheckMode mode) async {
    final seq = ++_statusSeq;
    final state = context.appStateRead;

    setState(() {
      if (mode == _StatusCheckMode.initial) {
        _isCheckingStatus = true;
      } else if (mode == _StatusCheckMode.refresh ||
          mode == _StatusCheckMode.manual) {
        _isRefreshing = true;
      }
      _statusError = null;
    });

    try {
      final nextStatus = await BotRepository.getStatus();
      if (!mounted || seq != _statusSeq) return null;
      widget.onServiceUnavailableChange?.call(false);

      final wasNotJoined = _botStatus != null && !_botStatus!.joined;
      if (wasNotJoined && nextStatus.joined) {
        state.showToast(
          state.t('assistant_bot_toast_joined'),
          type: ToastType.success,
        );
      }

      setState(() {
        _botStatus = nextStatus;
        if (nextStatus.joined) {
          _pendingJoinUrl = null;
          _confirmLeave = false;
        }
        _isCheckingStatus = false;
        _isRefreshing = false;
      });

      if (nextStatus.joined) {
        unawaited(_loadPrompts(silent: mode == _StatusCheckMode.refresh));
      } else if (mode == _StatusCheckMode.manual) {
        state.showToast(state.t('assistant_bot_still_waiting'));
      }
      return nextStatus;
    } catch (e) {
      if (!mounted || seq != _statusSeq) return null;
      final statusCode = e is ApiException ? e.statusCode : null;
      if (isBotServiceComingSoonStatus(statusCode)) {
        widget.onServiceUnavailableChange?.call(true);
        setState(() {
          _isCheckingStatus = false;
          _isRefreshing = false;
        });
        return null;
      }
      widget.onServiceUnavailableChange?.call(false);
      final msg = e.toString().trim();
      setState(() {
        if (mode == _StatusCheckMode.initial ||
            mode == _StatusCheckMode.refresh ||
            mode == _StatusCheckMode.manual) {
          _statusError =
              msg.isNotEmpty ? msg : state.t('assistant_bot_status_error');
        }
        _isCheckingStatus = false;
        _isRefreshing = false;
      });
      return null;
    }
  }

  Future<void> _handleJoinBot() async {
    final state = context.appStateRead;
    setState(() {
      _isJoining = true;
      _statusError = null;
    });

    try {
      final joinRes = await BotRepository.join();
      if (!mounted) return;

      final safeUri = _parseSafeTelegramUri(joinRes.redirectUrl);

      // Immediately verify whether backend refreshed an existing join
      BotStatusData? updatedStatus;
      try {
        updatedStatus = await BotRepository.getStatus();
      } catch (_) {
        updatedStatus = null;
      }
      if (!mounted) return;

      if (updatedStatus?.joined == true) {
        setState(() {
          _botStatus = updatedStatus;
          _pendingJoinUrl = null;
          _confirmLeave = false;
        });
        state.showToast(
          state.t('assistant_bot_toast_joined'),
          type: ToastType.success,
        );
        unawaited(_loadPrompts());
        return;
      }

      if (safeUri != null) {
        setState(() {
          _pendingJoinUrl = safeUri.toString();
        });
        final launched = await _openTelegramExternally(safeUri);
        if (!mounted) return;
        if (!launched) {
          state.showToast(
            state.t('could_not_open_link'),
            type: ToastType.error,
          );
        }
      } else {
        state.showToast(
          state.t('assistant_bot_status_error'),
          type: ToastType.error,
        );
      }
    } catch (e) {
      if (!mounted) return;
      final statusCode = e is ApiException ? e.statusCode : null;
      if (isBotServiceComingSoonStatus(statusCode)) {
        widget.onServiceUnavailableChange?.call(true);
        return;
      }
      final msg = e.toString().trim();
      state.showToast(
        msg.isNotEmpty ? msg : state.t('assistant_bot_status_error'),
        type: ToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isJoining = false;
        });
      }
    }
  }

  Future<void> _handleLeaveBot() async {
    final state = context.appStateRead;
    setState(() {
      _isLeaving = true;
      _confirmLeave = false;
    });

    try {
      await BotRepository.leave();
      if (!mounted) return;

      setState(() {
        _botStatus = BotStatusData(
          userId: _botStatus?.userId ?? '',
          joined: false,
          memberships: const [],
        );
        _pendingJoinUrl = null;
        _confirmDeleteSlot = null;
        _slotErrors.clear();
      });
      state.showToast(state.t('assistant_bot_toast_left'));
    } catch (e) {
      if (!mounted) return;
      final statusCode = e is ApiException ? e.statusCode : null;
      if (isBotServiceComingSoonStatus(statusCode)) {
        widget.onServiceUnavailableChange?.call(true);
        return;
      }
      final msg = e.toString().trim();
      state.showToast(
        msg.isNotEmpty ? msg : state.t('assistant_bot_status_error'),
        type: ToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLeaving = false;
        });
      }
    }
  }

  Future<void> _handleSaveSlot(_SlotMeta meta) async {
    final state = context.appStateRead;
    final slot = meta.slot;
    final trimmed = _controllers[slot]!.text.trim();
    final isActive = _draftActive[slot] ?? true;

    if (trimmed.isEmpty) {
      setState(() {
        _slotErrors[slot] = state.t('assistant_validation_empty');
      });
      return;
    }

    setState(() {
      _savingSlot = slot;
      _confirmDeleteSlot = null;
      _slotErrors.remove(slot);
    });

    try {
      final saved = await UserPromptsRepository.upsert(
        slot,
        prompt: trimmed,
        isActive: isActive,
      );
      if (!mounted) return;

      setState(() {
        _savedSlots = {..._savedSlots, slot: saved};
        _controllers[slot]!.text = saved.prompt;
        _draftActive[slot] = saved.isActive;
      });
      state.showToast(
        state.t('assistant_toast_saved', {'slot': state.t(meta.labelKey)}),
        type: ToastType.success,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().trim();
      state.showToast(
        msg.isNotEmpty ? msg : state.t('assistant_load_error'),
        type: ToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _savingSlot = null;
        });
      }
    }
  }

  Future<void> _handleBatchSave(List<TimeOfDaySlot> dirtySlots) async {
    if (dirtySlots.isEmpty) return;
    final state = context.appStateRead;

    final payload = dirtySlots.map((slot) {
      return UserPromptSlotUpsertPayload(
        timeOfDay: slot,
        prompt: _controllers[slot]!.text.trim(),
        isActive: _draftActive[slot] ?? true,
      );
    }).toList();

    setState(() {
      _isBatchSaving = true;
      _confirmDeleteSlot = null;
      _slotErrors.clear();
    });

    try {
      final listData = await UserPromptsRepository.batchUpsert(payload);
      if (!mounted) return;

      setState(() {
        _savedSlots = listData.slots;
        _syncDraftsFromSlots(listData.slots);
      });
      state.showToast(
        state.t('assistant_toast_saved_all', {'count': payload.length}),
        type: ToastType.success,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().trim();
      state.showToast(
        msg.isNotEmpty ? msg : state.t('assistant_load_error'),
        type: ToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isBatchSaving = false;
        });
      }
    }
  }

  Future<void> _handleToggleSlotActive(_SlotMeta meta) async {
    final state = context.appStateRead;
    final slot = meta.slot;
    final existing = _savedSlots[slot];
    final draftPrompt = _controllers[slot]!.text.trim();
    final nextActive = !(_draftActive[slot] ?? true);

    if (existing != null && draftPrompt == existing.prompt.trim()) {
      setState(() {
        _togglingSlot = slot;
      });
      try {
        final updated = await UserPromptsRepository.upsert(
          slot,
          prompt: existing.prompt,
          isActive: nextActive,
        );
        if (!mounted) return;

        setState(() {
          _savedSlots = {..._savedSlots, slot: updated};
          _controllers[slot]!.text = updated.prompt;
          _draftActive[slot] = updated.isActive;
        });
        state.showToast(
          state.t(
            nextActive
                ? 'assistant_toast_toggled_on'
                : 'assistant_toast_toggled_off',
            {'slot': state.t(meta.labelKey)},
          ),
          type: ToastType.success,
        );
      } catch (e) {
        if (!mounted) return;
        final msg = e.toString().trim();
        state.showToast(
          msg.isNotEmpty ? msg : state.t('assistant_load_error'),
          type: ToastType.error,
        );
      } finally {
        if (mounted) {
          setState(() {
            _togglingSlot = null;
          });
        }
      }
      return;
    }

    setState(() {
      _draftActive[slot] = nextActive;
      _slotErrors.remove(slot);
    });
  }

  Future<void> _handleDeleteSlot(_SlotMeta meta) async {
    final state = context.appStateRead;
    final slot = meta.slot;
    setState(() {
      _deletingSlot = slot;
      _confirmDeleteSlot = null;
    });

    try {
      await UserPromptsRepository.remove(slot);
      if (!mounted) return;

      setState(() {
        _savedSlots = {..._savedSlots, slot: null};
        _controllers[slot]!.clear();
        _draftActive[slot] = true;
        _slotErrors.remove(slot);
      });
      state.showToast(
        state.t('assistant_toast_deleted', {'slot': state.t(meta.labelKey)}),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().trim();
      state.showToast(
        msg.isNotEmpty ? msg : state.t('assistant_load_error'),
        type: ToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _deletingSlot = null;
        });
      }
    }
  }

  String? _connectedAccountLabel() {
    final memberships = _botStatus?.memberships ?? const <BotMembershipItem>[];
    if (memberships.isEmpty) return null;
    final active = memberships.firstWhere(
      (m) => m.status == 'joined',
      orElse: () => memberships.first,
    );
    final username = active.username?.trim();
    if (username != null && username.isNotEmpty) return '@$username';
    final fullName = [active.firstName, active.lastName]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .join(' ');
    return fullName.isNotEmpty ? fullName : null;
  }

  String? _formatUpdatedTimestamp(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(iso)?.toLocal();
    if (parsed == null) return null;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = months[parsed.month - 1];
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '$month ${parsed.day}, $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final isDark = context.isDarkMode;
    final isJoined = _botStatus?.joined == true;

    final isPromptBusy = _savingSlot != null ||
        _isBatchSaving ||
        _deletingSlot != null ||
        _togglingSlot != null;
    final isBotBusy = _isCheckingStatus || _isJoining || _isLeaving;

    final activeCount = TimeOfDaySlot.values
        .where((slot) => _savedSlots[slot]?.isActive == true)
        .length;

    final dirtyUpsertSlots = TimeOfDaySlot.values
        .where(
          (slot) =>
              _isSlotDirty(slot) && _controllers[slot]!.text.trim().isNotEmpty,
        )
        .toList();

    final connectedLabel = _connectedAccountLabel();
    String? currentWindowLabel;
    if (_currentWindowSlot != null) {
      final found = _slotConfigs.firstWhere(
        (m) => m.slot == _currentWindowSlot,
        orElse: () => _slotConfigs.first,
      );
      currentWindowLabel = state.t(found.labelKey);
    }

    final successColor =
        isDark ? const Color(0xFF34D399) : const Color(0xFF047857);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Overview & Telegram Bot Status / Join-Leave Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.line),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stackControls = constraints.maxWidth < 600;

              final summaryColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AiAssistantIcon(size: 20, color: c.badge),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          state.t('assistant_title'),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    state.t('assistant_subtitle'),
                    style: TextStyle(
                      fontSize: 13.5,
                      color: c.muted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (_isCheckingStatus)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.accent,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              state.t('assistant_bot_checking'),
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                          ],
                        )
                      else if (isJoined) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 15,
                              color: successColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              connectedLabel != null
                                  ? '${state.t('assistant_bot_connected')} ($connectedLabel)'
                                  : state.t('assistant_bot_connected'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: successColor,
                              ),
                            ),
                          ],
                        ),
                        Text('·', style: TextStyle(color: c.muted)),
                        Text(
                          state.t('assistant_configured_summary', {
                            'active': activeCount,
                          }),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        if (currentWindowLabel != null) ...[
                          Text('·', style: TextStyle(color: c.muted)),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: c.badge,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${state.t('assistant_current_slot_label')}: ',
                                style: TextStyle(fontSize: 12, color: c.muted),
                              ),
                              Text(
                                currentWindowLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.ink,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_resolvedTimezone.isNotEmpty) ...[
                          Text('·', style: TextStyle(color: c.muted)),
                          Text(
                            _resolvedTimezone,
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ],
                      ] else
                        Text(
                          state.t('assistant_bot_not_connected'),
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                    ],
                  ),
                ],
              );

              final actionControls = (!_isCheckingStatus && _statusError == null)
                  ? Column(
                      crossAxisAlignment: stackControls
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.end,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (isJoined)
                              if (_confirmLeave) ...[
                                _ActionButton(
                                  label: _isLeaving
                                      ? state.t('assistant_bot_leaving')
                                      : state.t('assistant_bot_confirm_leave'),
                                  icon: Icons.logout_rounded,
                                  loading: _isLeaving,
                                  backgroundColor: c.danger,
                                  foregroundColor: Colors.white,
                                  onPressed: (isBotBusy || isPromptBusy)
                                      ? null
                                      : _handleLeaveBot,
                                ),
                                _ActionButton(
                                  label: state.t('assistant_cancel'),
                                  backgroundColor: c.surface,
                                  foregroundColor: c.ink,
                                  borderColor: c.line,
                                  onPressed: isBotBusy
                                      ? null
                                      : () =>
                                          setState(() => _confirmLeave = false),
                                ),
                              ] else
                                _ActionButton(
                                  label: state.t('assistant_bot_leave_btn'),
                                  icon: Icons.logout_rounded,
                                  backgroundColor: c.surface,
                                  foregroundColor: c.danger,
                                  borderColor: c.line,
                                  onPressed: (isBotBusy || isPromptBusy)
                                      ? null
                                      : () =>
                                          setState(() => _confirmLeave = true),
                                )
                            else
                              _ActionButton(
                                label: _isJoining
                                    ? state.t('assistant_bot_joining')
                                    : state.t('assistant_bot_join_btn'),
                                customIcon: const TelegramBotIcon(
                                  size: 16,
                                  color: Colors.white,
                                ),
                                loading: _isJoining,
                                backgroundColor: const Color(0xFF229ED9),
                                foregroundColor: Colors.white,
                                onPressed: isBotBusy ? null : _handleJoinBot,
                              ),
                            Tooltip(
                              message: state.t('assistant_refresh'),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: (isBotBusy ||
                                        _isRefreshing ||
                                        isPromptBusy)
                                    ? null
                                    : () => _checkBotStatus(
                                          _StatusCheckMode.refresh,
                                        ),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: c.field,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: c.line),
                                  ),
                                  child: Center(
                                    child: _isRefreshing
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: c.ink,
                                            ),
                                          )
                                        : Icon(
                                            Icons.refresh_rounded,
                                            size: 18,
                                            color: c.ink,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!isJoined) ...[
                          const SizedBox(height: 6),
                          Text(
                            state.t('assistant_telegram_hint'),
                            textAlign: stackControls
                                ? TextAlign.left
                                : TextAlign.right,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ],
                    )
                  : null;

              if (stackControls) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    summaryColumn,
                    if (actionControls != null) ...[
                      const SizedBox(height: 14),
                      actionControls,
                    ],
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: summaryColumn),
                  if (actionControls != null) ...[
                    const SizedBox(width: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: actionControls,
                    ),
                  ],
                ],
              );
            },
          ),
        ),

        const SizedBox(height: 16),

        // State 1: Checking /v1/status
        if (_isCheckingStatus)
          _StatusSkeletonCard(message: state.t('assistant_bot_checking'))
        // State 2: Status check failed
        else if (_statusError != null)
          ErrorView(
            message: _statusError!,
            onRetry: () => _checkBotStatus(_StatusCheckMode.initial),
          )
        // State 3: Not joined yet -> Join flow only (no prompt editors visible)
        else if (!isJoined)
          _buildNotJoinedCard(context, state, c)
        // State 4a: Joined -> Loading prompts
        else if (_isLoadingPrompts)
          _StatusSkeletonCard(
            message: state.t('assistant_loading'),
            cardHeight: 190,
          )
        // State 4b: Joined -> Prompts failed to load
        else if (_promptsError != null)
          ErrorView(
            message: _promptsError!,
            onRetry: () => _loadPrompts(),
          )
        // State 4c: Joined -> Show ALL 4 daily prompt text editors
        else
          _buildJoinedEditorsSection(
            context,
            state,
            c,
            successColor,
            dirtyUpsertSlots,
            isPromptBusy,
          ),
      ],
    );
  }

  Widget _buildNotJoinedCard(
    BuildContext context,
    AppState state,
    AppColors c,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: _pendingJoinUrl != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.t('assistant_bot_pending_title'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  state.t('assistant_bot_pending_desc'),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: c.muted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _ActionButton(
                      label: state.t('assistant_bot_open_telegram'),
                      customIcon: const TelegramBotIcon(
                        size: 16,
                        color: Colors.white,
                      ),
                      trailingIcon: Icons.open_in_new_rounded,
                      backgroundColor: const Color(0xFF229ED9),
                      foregroundColor: Colors.white,
                      onPressed: () {
                        final uri = _parseSafeTelegramUri(_pendingJoinUrl!);
                        if (uri != null) {
                          unawaited(_openTelegramExternally(uri));
                        }
                      },
                    ),
                    _ActionButton(
                      label: state.t('assistant_bot_check_status'),
                      icon: Icons.refresh_rounded,
                      loading: _isRefreshing,
                      backgroundColor: c.field,
                      foregroundColor: c.ink,
                      borderColor: c.line,
                      onPressed: (_isRefreshing || _isCheckingStatus)
                          ? null
                          : () => _checkBotStatus(_StatusCheckMode.manual),
                    ),
                  ],
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.t('assistant_bot_join_card_title'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  state.t('assistant_bot_join_card_desc'),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: c.muted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: c.line),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 600 ? 4 : 2;
                    const spacing = 10.0;
                    final tileWidth =
                        (constraints.maxWidth - (spacing * (cols - 1))) / cols;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: _slotConfigs.map((meta) {
                        return SizedBox(
                          width: tileWidth,
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: c.field,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.line),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Icon(
                                    meta.icon,
                                    size: 16,
                                    color: c.badge,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        state.t(meta.labelKey),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: c.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        state.t(meta.hoursKey),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 16),
                _ActionButton(
                  label: _isJoining
                      ? state.t('assistant_bot_joining')
                      : state.t('assistant_bot_join_btn'),
                  customIcon: const TelegramBotIcon(
                    size: 16,
                    color: Colors.white,
                  ),
                  loading: _isJoining,
                  backgroundColor: const Color(0xFF229ED9),
                  foregroundColor: Colors.white,
                  onPressed: _isJoining ? null : _handleJoinBot,
                ),
              ],
            ),
    );
  }

  Widget _buildJoinedEditorsSection(
    BuildContext context,
    AppState state,
    AppColors c,
    Color successColor,
    List<TimeOfDaySlot> dirtyUpsertSlots,
    bool isPromptBusy,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                state.t('assistant_prompts_heading'),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                ),
              ),
            ),
            if (dirtyUpsertSlots.length > 1)
              PillButton(
                label: _isBatchSaving
                    ? state.t('assistant_saving')
                    : state.t('assistant_save_all', {
                        'count': dirtyUpsertSlots.length,
                      }),
                icon: Icons.check_rounded,
                loading: _isBatchSaving,
                compact: true,
                onPressed: isPromptBusy
                    ? null
                    : () => _handleBatchSave(dirtyUpsertSlots),
              ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 680;
            const gap = 14.0;
            final cardWidth = twoCol
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: _slotConfigs.map((meta) {
                return SizedBox(
                  width: cardWidth,
                  child: _buildSlotCard(
                    context,
                    state,
                    c,
                    successColor,
                    meta,
                    isPromptBusy,
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSlotCard(
    BuildContext context,
    AppState state,
    AppColors c,
    Color successColor,
    _SlotMeta meta,
    bool isPromptBusy,
  ) {
    final slot = meta.slot;
    final saved = _savedSlots[slot];
    final controller = _controllers[slot]!;
    final draftActive = _draftActive[slot] ?? true;
    final dirty = _isSlotDirty(slot);
    final rawLength = controller.text.length;
    final trimmed = controller.text.trim();
    final trimmedLen = trimmed.length;
    final isNow = _currentWindowSlot == slot;
    final isSavingThis = _savingSlot == slot;
    final isDeletingThis = _deletingSlot == slot;
    final isTogglingThis = _togglingSlot == slot;
    final errorMsg = _slotErrors[slot];
    final updatedLabel = _formatUpdatedTimestamp(saved?.updatedAt);

    String statusText = state.t('assistant_status_empty');
    Color statusColor = c.muted;
    FontWeight statusWeight = FontWeight.w500;
    if (dirty) {
      statusText = state.t('assistant_status_unsaved');
      statusColor = c.badge;
      statusWeight = FontWeight.w600;
    } else if (saved != null) {
      if (saved.isActive) {
        statusText = state.t('assistant_status_active');
        statusColor = successColor;
        statusWeight = FontWeight.w600;
      } else {
        statusText = state.t('assistant_status_paused');
        statusColor = c.muted;
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isNow ? c.accent : c.line,
          width: isNow ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Card Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isNow ? c.accentSoft : c.field,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isNow ? c.accent.withAlpha(90) : c.line,
                  ),
                ),
                child: Icon(
                  meta.icon,
                  size: 17,
                  color: isNow ? c.accent : c.badge,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          state.t(meta.labelKey),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                        Text(
                          state.t(meta.hoursKey),
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                        if (isNow)
                          Text(
                            '· ${state.t('assistant_active_now')}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.badge,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 12,
                            color: statusColor,
                            fontWeight: statusWeight,
                          ),
                        ),
                        if (updatedLabel != null) ...[
                          Text('·', style: TextStyle(fontSize: 12, color: c.muted)),
                          Text(
                            state.t('assistant_updated_at', {
                              'time': updatedLabel,
                            }),
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (isTogglingThis)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.accent,
                    ),
                  ),
                )
              else
                Semantics(
                  label:
                      '${state.t(meta.labelKey)} — ${state.t('assistant_toggle_label')}',
                  child: Switch.adaptive(
                    value: draftActive,
                    activeTrackColor: c.accent,
                    onChanged: isPromptBusy
                        ? null
                        : (_) => _handleToggleSlotActive(meta),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),
          Divider(height: 1, color: c.line),
          const SizedBox(height: 12),

          // Prompt Label + Live Char Counter
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                state.t('assistant_prompt_label'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              Text(
                state.t('assistant_char_count', {
                  'count': rawLength,
                  'max': _maxPromptChars,
                }),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: rawLength >= _maxPromptChars
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: rawLength >= _maxPromptChars ? c.danger : c.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          TextField(
            controller: controller,
            enabled: !isPromptBusy,
            maxLength: _maxPromptChars,
            minLines: 4,
            maxLines: 6,
            onChanged: (_) {
              setState(() {
                _slotErrors.remove(slot);
              });
            },
            buildCounter: (
              context, {
              required currentLength,
              required isFocused,
              required maxLength,
            }) =>
                const SizedBox.shrink(),
            style: TextStyle(fontSize: 13.5, color: c.ink, height: 1.45),
            decoration: InputDecoration(
              hintText: state.t('assistant_prompt_placeholder'),
              hintStyle: TextStyle(fontSize: 13, color: c.muted),
              filled: true,
              fillColor: c.field,
              contentPadding: const EdgeInsets.all(12),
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
                borderSide: BorderSide(color: c.accent, width: 1.4),
              ),
            ),
          ),

          if (errorMsg != null) ...[
            const SizedBox(height: 4),
            Text(
              errorMsg,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: c.danger,
              ),
            ),
          ],

          const SizedBox(height: 10),
          Text(
            state.t('assistant_templates_label'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 6),

          for (final tplKey in meta.templateKeys)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: isPromptBusy
                    ? null
                    : () {
                        setState(() {
                          controller.text = state.t(tplKey);
                          _slotErrors.remove(slot);
                        });
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.field,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          state.t(tplKey),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.ink,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        state.t('assistant_use_template'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.badge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 6),
          Divider(height: 1, color: c.line),
          const SizedBox(height: 10),

          // Slot Action Bar
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ActionButton(
                    label: isSavingThis
                        ? state.t('assistant_saving')
                        : state.t('assistant_save_slot'),
                    icon: Icons.save_outlined,
                    loading: isSavingThis,
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    onPressed: (isPromptBusy ||
                            trimmedLen == 0 ||
                            (!dirty && saved != null))
                        ? null
                        : () => _handleSaveSlot(meta),
                  ),
                  _ActionButton(
                    label: state.t('assistant_test_research'),
                    icon: Icons.play_arrow_rounded,
                    backgroundColor: c.surface,
                    foregroundColor: c.ink,
                    borderColor: c.line,
                    onPressed: (isPromptBusy || trimmedLen == 0)
                        ? null
                        : () => widget.onRunInNewsSearch(trimmed),
                  ),
                ],
              ),
              if (saved != null)
                if (_confirmDeleteSlot == slot)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _ActionButton(
                        label: state.t('assistant_confirm_delete'),
                        icon: Icons.delete_outline_rounded,
                        loading: isDeletingThis,
                        compact: true,
                        backgroundColor: c.danger,
                        foregroundColor: Colors.white,
                        onPressed: isPromptBusy
                            ? null
                            : () => _handleDeleteSlot(meta),
                      ),
                      _ActionButton(
                        label: state.t('assistant_cancel'),
                        compact: true,
                        backgroundColor: c.surface,
                        foregroundColor: c.ink,
                        borderColor: c.line,
                        onPressed: isPromptBusy
                            ? null
                            : () => setState(() => _confirmDeleteSlot = null),
                      ),
                    ],
                  )
                else
                  _ActionButton(
                    label: state.t('assistant_delete'),
                    icon: Icons.delete_outline_rounded,
                    compact: true,
                    backgroundColor: c.surface,
                    foregroundColor: c.danger,
                    borderColor: c.line,
                    onPressed: isPromptBusy
                        ? null
                        : () => setState(() => _confirmDeleteSlot = slot),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusSkeletonCard extends StatelessWidget {
  const _StatusSkeletonCard({
    required this.message,
    this.cardHeight = 128,
  });

  final String message;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(fontSize: 13.5, color: c.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCol = constraints.maxWidth >= 680;
              const gap = 12.0;
              final itemWidth = twoCol
                  ? (constraints.maxWidth - gap) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: List.generate(4, (_) {
                  return ShimmerBox(
                    width: itemWidth,
                    height: cardHeight,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                  );
                }),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.icon,
    this.customIcon,
    this.trailingIcon,
    this.loading = false,
    this.compact = false,
    this.onPressed,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final IconData? icon;
  final Widget? customIcon;
  final IconData? trailingIcon;
  final bool loading;
  final bool compact;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;
    return Opacity(
      opacity: disabled ? 0.52 : 1.0,
      child: InkWell(
        borderRadius: BorderRadius.circular(compact ? 10 : 12),
        onTap: disabled ? null : onPressed,
        child: Container(
          height: compact ? 34 : 38,
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(compact ? 10 : 12),
            border: borderColor != null ? Border.all(color: borderColor!) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading) ...[
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: foregroundColor,
                  ),
                ),
                const SizedBox(width: 7),
              ] else if (customIcon != null) ...[
                customIcon!,
                const SizedBox(width: 7),
              ] else if (icon != null) ...[
                Icon(icon, size: compact ? 15 : 16, color: foregroundColor),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w600,
                  color: foregroundColor,
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 6),
                Icon(trailingIcon, size: 14, color: foregroundColor),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
