import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/bot_status_utils.dart';
import '../widgets/ai_assistant_icon.dart';
import '../widgets/animations.dart';
import '../widgets/my_assistant_panel.dart';
import '../widgets/pill_button.dart';
import '../widgets/result_tile.dart';

enum AgentMode { briefing, verify, trends }

enum _AgentSectionTab { assistant, research }

class _AgentStep {
  const _AgentStep({
    required this.key,
    required this.done,
    required this.active,
  });

  final String key;
  final bool done;
  final bool active;
}

class AgentScreen extends StatefulWidget {
  const AgentScreen({super.key});

  @override
  State<AgentScreen> createState() => _AgentScreenState();
}

class _AgentScreenState extends State<AgentScreen> {
  final TextEditingController _queryCtrl = TextEditingController();
  late final FocusNode _queryFocus;
  _AgentSectionTab _activeTab = _AgentSectionTab.research;
  bool _userSelectedTab = false;
  AgentMode _mode = AgentMode.briefing;
  bool _running = false;
  String? _activeQuery;
  String? _error;
  List<_AgentStep> _steps = const [];
  List<ArticleData> _articles = const [];
  List<ArticleData> _trending = const [];
  int? _resultTopicId;
  bool _botComingSoon = false;
  bool _checkingBotAvailability = false;
  int _botCheckSeq = 0;
  String? _lastBotCheckUserId;
  int _lastBotRecoveryCount = -1;
  bool _hasTriggeredInitialBotCheck = false;

  @override
  void initState() {
    super.initState();
    _queryFocus = FocusNode(onKeyEvent: _handleQueryKeyEvent);
  }

  Future<void> _checkBotAvailability() async {
    final seq = ++_botCheckSeq;
    if (mounted) {
      setState(() {
        _checkingBotAvailability = true;
      });
    }
    try {
      await BotRepository.getStatus();
      if (!mounted || seq != _botCheckSeq) return;
      setState(() {
        _botComingSoon = false;
        _checkingBotAvailability = false;
      });
    } catch (e) {
      if (!mounted || seq != _botCheckSeq) return;
      final statusCode = e is ApiException ? e.statusCode : null;
      setState(() {
        _botComingSoon = isBotServiceComingSoonStatus(statusCode);
        _checkingBotAvailability = false;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.appState;
    final canAccessAssistant =
        state.isAuthenticated && !state.forcePasswordDialogOpen;
    if (!canAccessAssistant) {
      _userSelectedTab = false;
      _activeTab = _AgentSectionTab.research;
    } else if (!_userSelectedTab) {
      _activeTab = _AgentSectionTab.assistant;
    }

    if (!canAccessAssistant) {
      _botCheckSeq += 1;
      _hasTriggeredInitialBotCheck = true;
      _lastBotCheckUserId = null;
      _lastBotRecoveryCount = state.onlineRecoveryCount;
      _botComingSoon = false;
      _checkingBotAvailability = false;
      return;
    }

    final currentUserId = state.user?.userId;
    final recoveryCount = state.onlineRecoveryCount;
    if (!_hasTriggeredInitialBotCheck ||
        _lastBotCheckUserId != currentUserId ||
        _lastBotRecoveryCount != recoveryCount) {
      _hasTriggeredInitialBotCheck = true;
      _lastBotCheckUserId = currentUserId;
      _lastBotRecoveryCount = recoveryCount;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_checkBotAvailability());
        }
      });
    }
  }

  void _selectTab(_AgentSectionTab tab) {
    setState(() {
      _userSelectedTab = true;
      _activeTab = tab;
    });
  }

  KeyEventResult _handleQueryKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !_running) {
      _runMission(_queryCtrl.text);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    _queryFocus.dispose();
    super.dispose();
  }

  void _resetTask() {
    setState(() {
      _activeQuery = null;
      _error = null;
      _steps = const [];
      _articles = const [];
      _trending = const [];
      _resultTopicId = null;
      _queryCtrl.clear();
    });
  }

  Future<void> _runMission(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty || _running) return;
    _queryCtrl.text = query;

    final includeTrends = _mode == AgentMode.trends;
    final stepKeys = [
      'agent_step_plan',
      'agent_step_search',
      if (includeTrends) 'agent_step_latest',
      'agent_step_synthesize',
    ];

    void setStepProgress(int activeIdx, {bool allDone = false}) {
      if (!mounted) return;
      setState(() {
        _steps = [
          for (var i = 0; i < stepKeys.length; i++)
            _AgentStep(
              key: stepKeys[i],
              done: allDone || i < activeIdx,
              active: !allDone && i == activeIdx,
            ),
        ];
      });
    }

    setState(() {
      _running = true;
      _activeQuery = query;
      _error = null;
      _articles = const [];
      _trending = const [];
      _resultTopicId = null;
    });

    setStepProgress(0);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;

    setStepProgress(1);
    try {
      final searchRes = await NewsRepository.search(query: query);
      if (!mounted) return;

      var trendList = const <ArticleData>[];
      if (includeTrends) {
        setStepProgress(2);
        final latestRes = await NewsRepository.latest(
          page: 1,
          limit: 12,
          explain: true,
        );
        if (!mounted) return;
        trendList = latestRes.data;
      }

      setStepProgress(stepKeys.length - 1);
      await Future<void>.delayed(const Duration(milliseconds: 240));
      if (!mounted) return;

      setStepProgress(stepKeys.length, allDone: true);
      setState(() {
        _articles = searchRes.data;
        _trending = trendList;
        _resultTopicId = searchRes.topicId;
        _running = false;
      });

      if (searchRes.topicId != null && context.appStateRead.isAuthenticated) {
        context.appStateRead.loadTopics(reset: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final distinctSources = _articles
        .map((a) => (a.source ?? '').trim())
        .where((s) => s.isNotEmpty)
        .toSet();

    final missions = [
      state.t('agent_mission_1'),
      state.t('agent_mission_2'),
      state.t('agent_mission_3'),
      state.t('agent_mission_4'),
    ];

    final isWide = MediaQuery.sizeOf(context).width >= 768;
    final canAccessAssistant =
        state.isAuthenticated && !state.forcePasswordDialogOpen;
    final showAssistant =
        canAccessAssistant && _activeTab == _AgentSectionTab.assistant;

    if (_botComingSoon) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final minHeight =
              (constraints.maxHeight - 64).clamp(0.0, double.infinity);
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(isWide ? 32 : 28),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: c.line),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(24),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: c.accentSoft,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.line),
                          ),
                          child: Center(
                            child: AiAssistantIcon(
                              size: 28,
                              color: c.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          state.t('agent_coming_soon_title'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isWide ? 24 : 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          state.t('agent_coming_soon_desc'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: c.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        PillButton(
                          label: state.t('retry'),
                          icon: Icons.refresh_rounded,
                          variant: PillButtonVariant.outlined,
                          loading: _checkingBotAvailability,
                          onPressed: _checkingBotAvailability
                              ? null
                              : () => unawaited(_checkBotAvailability()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(isWide ? 24 : 16, 22, isWide ? 24 : 16, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Obsidian AI Console Header
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF080D1B),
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
                          opacity: 0.42,
                          child: Image.asset(
                            'assets/images/ai_briefing_backdrop.jpg',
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
                                const Color(0xFF080D1B).withAlpha(235),
                                const Color(0xFF0F172A).withAlpha(200),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(isWide ? 22 : 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(18),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.white.withAlpha(46),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Image.asset(
                                    'assets/images/ai_intelligence_core.jpg',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Center(
                                      child: AiAssistantIcon(
                                        size: 22,
                                        color: c.aiCyan,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        state.t('agent_title'),
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        state.t('agent_subtitle'),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          color: Color(0xFFCBD5E1),
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!showAssistant && _activeQuery != null) ...[
                                  const SizedBox(width: 10),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: _running ? null : _resetTask,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withAlpha(20),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: Colors.white.withAlpha(56),
                                        ),
                                      ),
                                      child: Text(
                                        state.t('agent_new_task'),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),

                            // Signed-in Tab Switcher: My Assistant first, then News Search
                            if (canAccessAssistant) ...[
                              const SizedBox(height: 16),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(18),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.white.withAlpha(36),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: isWide
                                        ? MainAxisSize.min
                                        : MainAxisSize.max,
                                    children: [
                                      _AgentTabButton(
                                        expand: !isWide,
                                        selected: _activeTab ==
                                            _AgentSectionTab.assistant,
                                        onDarkHeader: true,
                                        label: state.t('agent_tab_assistant'),
                                        leading: AiAssistantIcon(
                                          size: 16,
                                          color: _activeTab ==
                                                  _AgentSectionTab.assistant
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFFCBD5E1),
                                        ),
                                        onTap: () => _selectTab(
                                          _AgentSectionTab.assistant,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      _AgentTabButton(
                                        expand: !isWide,
                                        selected: _activeTab ==
                                            _AgentSectionTab.research,
                                        onDarkHeader: true,
                                        label: state.t('agent_tab_research'),
                                        leading: Icon(
                                          Icons.search_rounded,
                                          size: 16,
                                          color: _activeTab ==
                                                  _AgentSectionTab.research
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFFCBD5E1),
                                        ),
                                        onTap: () => _selectTab(
                                          _AgentSectionTab.research,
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
                  ),
                ),
                const SizedBox(height: 20),

                if (showAssistant)
                  MyAssistantPanel(
                    onRunInNewsSearch: (promptText) {
                      _selectTab(_AgentSectionTab.research);
                      _runMission(promptText);
                    },
                    onServiceUnavailableChange: (unavailable) {
                      if (mounted && _botComingSoon != unavailable) {
                        setState(() => _botComingSoon = unavailable);
                      }
                    },
                  )
                else ...[

                // Mode selector cards
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 640;
                    final cards = [
                      _ModeCard(
                        title: state.t('agent_mode_briefing'),
                        desc: state.t('agent_mode_briefing_desc'),
                        icon: Icons.summarize_outlined,
                        selected: _mode == AgentMode.briefing,
                        onTap: () => setState(() => _mode = AgentMode.briefing),
                      ),
                      _ModeCard(
                        title: state.t('agent_mode_verify'),
                        desc: state.t('agent_mode_verify_desc'),
                        icon: Icons.fact_check_outlined,
                        selected: _mode == AgentMode.verify,
                        onTap: () => setState(() => _mode = AgentMode.verify),
                      ),
                      _ModeCard(
                        title: state.t('agent_mode_trends'),
                        desc: state.t('agent_mode_trends_desc'),
                        icon: Icons.trending_up_rounded,
                        selected: _mode == AgentMode.trends,
                        onTap: () => setState(() => _mode = AgentMode.trends),
                      ),
                    ];
                    if (wide) {
                      return Row(
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: 10),
                          Expanded(child: cards[1]),
                          const SizedBox(width: 10),
                          Expanded(child: cards[2]),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        cards[0],
                        const SizedBox(height: 8),
                        cards[1],
                        const SizedBox(height: 8),
                        cards[2],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),

                // Input card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.line),
                    boxShadow: [
                      BoxShadow(
                        color: c.accent.withAlpha(14),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _queryCtrl,
                        focusNode: _queryFocus,
                        minLines: 2,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _runMission(_queryCtrl.text),
                        decoration: InputDecoration(
                          hintText: state.t('agent_input_placeholder'),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (isWide)
                            Text(
                              state.t('shift_enter_hint'),
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            )
                          else
                            const SizedBox.shrink(),
                          PillButton(
                            label: _running
                                ? state.t('agent_running')
                                : state.t('agent_run'),
                            icon: Icons.play_arrow_rounded,
                            loading: _running,
                            onPressed: _running
                                ? null
                                : () => _runMission(_queryCtrl.text),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Suggested missions & tracked topics (idle view)
                if (_activeQuery == null) ...[
                  const SizedBox(height: 22),
                  Text(
                    state.t('agent_missions_label'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: missions.map((mission) {
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _runMission(mission),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.line),
                          ),
                          child: Text(
                            mission,
                            style: TextStyle(fontSize: 13, color: c.ink),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  if (state.topics.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      state.t('agent_saved_topics'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: state.topics.take(8).map((topic) {
                        return InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => _runMission(topic.displayLabel),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: c.line),
                            ),
                            child: Text(
                              topic.displayLabel,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],

                // Execution plan steps
                if (_steps.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.t('agent_execution_plan'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ..._steps.map((step) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                if (step.done)
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 16,
                                    color: Colors.green,
                                  )
                                else if (step.active)
                                  SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.accent,
                                    ),
                                  )
                                else
                                  Icon(
                                    Icons.radio_button_unchecked,
                                    size: 16,
                                    color: c.muted,
                                  ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    state.t(step.key),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: step.done || step.active
                                          ? c.ink
                                          : c.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],

                // Error box
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: c.danger.withAlpha(22),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.danger.withAlpha(90)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(fontSize: 13, color: c.danger),
                          ),
                        ),
                        if (_activeQuery != null) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: state.t('retry'),
                            onPressed: () => _runMission(_activeQuery!),
                            icon: Icon(
                              Icons.refresh_rounded,
                              size: 18,
                              color: c.danger,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Synthesized Briefing Output
                if (!_running && _activeQuery != null && _error == null) ...[
                  const SizedBox(height: 20),
                  ChatAppearAnimation(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.accent.withAlpha(75)),
                        boxShadow: [
                          BoxShadow(
                            color: c.accent.withAlpha(14),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                state.t('agent_briefing_heading'),
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: c.ink,
                                ),
                              ),
                              const Spacer(),
                              PillButton(
                                label: state.t('agent_continue_chat'),
                                icon: Icons.chat_bubble_outline_rounded,
                                variant: PillButtonVariant.outlined,
                                compact: true,
                                onPressed: () => state.openResults(
                                  query: _resultTopicId == null
                                      ? _activeQuery
                                      : null,
                                  topicId: _resultTopicId,
                                  topicName: _activeQuery,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _StatChip(
                                label: state.t('agent_articles_count', {
                                  'count': _articles.length,
                                }),
                              ),
                              _StatChip(
                                label: state.t('agent_sources_count', {
                                  'count': distinctSources.length,
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _articles.isEmpty
                                ? state.t('agent_no_articles_note')
                                : _mode == AgentMode.trends
                                    ? state.t('agent_summary_trends', {
                                        'articles': _articles.length,
                                        'sources': distinctSources.length,
                                        'trending': _trending.length,
                                      })
                                    : state.t('agent_summary_found', {
                                        'articles': _articles.length,
                                        'sources': distinctSources.length,
                                        'query': _activeQuery!,
                                      }),
                            style: TextStyle(
                              fontSize: 14,
                              color: c.ink,
                              height: 1.5,
                            ),
                          ),
                          if (_articles.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Text(
                              state.t('agent_key_highlights'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: c.muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._articles.take(4).map((a) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '•  ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: c.ink,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        (a.title ?? '').trim(),
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: c.ink,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                  ),

                  if (_articles.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      state.t('agent_sources_heading'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < _articles.length; i++)
                      ChatAppearAnimation(
                        delayMs: (i * 30).clamp(0, 210),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ResultTile(
                            article: _articles[i],
                            streamKey: 'agent:${_activeQuery ?? ''}:$i',
                            animateStream: true,
                            searchQuery: _activeQuery,
                          ),
                        ),
                      ),
                  ],
                ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AgentTabButton extends StatelessWidget {
  const _AgentTabButton({
    required this.selected,
    required this.label,
    required this.leading,
    required this.onTap,
    this.expand = false,
    this.onDarkHeader = false,
  });

  final bool selected;
  final String label;
  final Widget leading;
  final VoidCallback onTap;
  final bool expand;
  final bool onDarkHeader;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activeBg = onDarkHeader ? Colors.white : c.card;
    final activeFg = onDarkHeader ? const Color(0xFF0F172A) : c.ink;
    final inactiveFg = onDarkHeader ? const Color(0xFFCBD5E1) : c.muted;
    final button = InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withAlpha(18),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            leading,
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? activeFg : inactiveFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return expand ? Expanded(child: button) : button;
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.desc,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String desc;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: selected ? c.accent : c.ink),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              desc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.muted, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.line),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: c.ink,
        ),
      ),
    );
  }
}
