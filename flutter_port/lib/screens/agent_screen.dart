import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../widgets/animations.dart';
import '../widgets/pill_button.dart';
import '../widgets/result_tile.dart';

enum AgentMode { briefing, verify, trends }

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
  AgentMode _mode = AgentMode.briefing;
  bool _running = false;
  String? _activeQuery;
  String? _error;
  List<_AgentStep> _steps = const [];
  List<ArticleData> _articles = const [];
  List<ArticleData> _trending = const [];
  int? _resultTopicId;

  @override
  void initState() {
    super.initState();
    _queryFocus = FocusNode(onKeyEvent: _handleQueryKeyEvent);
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
          explain: false,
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
                // Header
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.line),
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 21,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.t('agent_title'),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.t('agent_subtitle'),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: c.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_activeQuery != null)
                      PillButton(
                        label: state.t('agent_new_task'),
                        variant: PillButtonVariant.outlined,
                        compact: true,
                        onPressed: _running ? null : _resetTask,
                      ),
                  ],
                ),
                const SizedBox(height: 20),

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
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.line),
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
                            color: c.field,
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
                      color: c.field,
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
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.danger.withAlpha(22),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.danger.withAlpha(90)),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 13, color: c.danger),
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
                        color: c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.line),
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
            ),
          ),
        ),
      ],
    );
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
          color: selected ? c.accentSoft : c.surface,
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
                Icon(icon, size: 17, color: c.ink),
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
