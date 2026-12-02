import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../controllers/topics_controller.dart';
import '../../core/theme.dart';
import '../../data/models/article.dart';
import '../../data/models/topic.dart';
import '../../data/repositories/news_repository.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/result_tile.dart';

enum AgentMode { briefing, verify, trends }

enum _StepStatus { pending, active, done }

class _AgentStep {
  _AgentStep({required this.id, required this.labelKey, required this.status});

  final String id;
  final String labelKey;
  _StepStatus status;
}

class _AgentRunResult {
  const _AgentRunResult({
    required this.query,
    required this.mode,
    required this.articles,
    required this.trendingOverlapCount,
    this.topicId,
  });

  final String query;
  final AgentMode mode;
  final List<ArticleData> articles;
  final int trendingOverlapCount;
  final int? topicId;
}

/// Interactive AI News Research Agent workspace for Flutter (Mobile, Tablet, Desktop, Web).
///
/// Supports:
/// - 3 research modes: Deep Briefing, Source Check, Trend Scan
/// - Suggested bilingual missions & signed-in tracked topic quick-launch
/// - Live step-by-step execution trace
/// - Synthesized briefing with publisher breakdown & key headlines
/// - Direct handoff to Chat (`/topics/:id/entries` when signed in, `/search?q=...` otherwise)
class AgentPage extends StatefulWidget {
  const AgentPage({
    super.key,
    required this.onOpenArticle,
    required this.onContinueInChat,
  });

  final ValueChanged<ArticleData> onOpenArticle;

  /// Called when user clicks "Continue in Chat".
  /// If `topicId != null` and user is signed in, route to `/topics/$topicId/entries?label=...`.
  /// Otherwise route to `/search?q=...`.
  final void Function(String query, int? topicId) onContinueInChat;

  @override
  State<AgentPage> createState() => _AgentPageState();
}

class _AgentPageState extends State<AgentPage> {
  static const List<String> _missionKeys = [
    'agent_mission_1',
    'agent_mission_2',
    'agent_mission_3',
    'agent_mission_4',
  ];

  final TextEditingController _inputController = TextEditingController();
  final NewsRepository _newsRepo = Get.find<NewsRepository>();
  final AppController _appController = Get.find<AppController>();
  final TopicsController _topicsController = Get.find<TopicsController>();

  AgentMode _mode = AgentMode.briefing;
  bool _isRunning = false;
  String _activeQuery = '';
  String? _error;
  List<_AgentStep> _steps = [];
  _AgentRunResult? _result;
  int _runSeq = 0;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  List<_AgentStep> _buildSteps(AgentMode mode) {
    return [
      _AgentStep(id: 'plan', labelKey: 'agent_step_plan', status: _StepStatus.done),
      _AgentStep(id: 'search', labelKey: 'agent_step_search', status: _StepStatus.active),
      if (mode == AgentMode.trends)
        _AgentStep(id: 'latest', labelKey: 'agent_step_latest', status: _StepStatus.pending),
      _AgentStep(id: 'synthesize', labelKey: 'agent_step_synthesize', status: _StepStatus.pending),
    ];
  }

  void _setStep(String id, _StepStatus status) {
    if (!mounted) return;
    setState(() {
      for (final s in _steps) {
        if (s.id == id) s.status = status;
      }
    });
  }

  Future<void> _runAgent(String rawQuery, [AgentMode? overrideMode]) async {
    final q = rawQuery.trim();
    if (q.isEmpty) return;

    final selectedMode = overrideMode ?? _mode;
    final runId = ++_runSeq;

    setState(() {
      _activeQuery = q;
      _inputController.text = q;
      _error = null;
      _result = null;
      _isRunning = true;
      _steps = _buildSteps(selectedMode);
    });

    try {
      final isSignedIn = _appController.user.value != null;
      final int? topicIdArg = isSignedIn ? null : 0;

      final searchRes = await _newsRepo.search(
        q,
        limit: 20,
        topicId: topicIdArg,
      );
      if (!mounted || runId != _runSeq) return;

      _setStep('search', _StepStatus.done);

      var trendingCount = 0;
      if (selectedMode == AgentMode.trends) {
        _setStep('latest', _StepStatus.active);
        try {
          final latestRes = await _newsRepo.latest(skip: 0, limit: 12);
          if (!mounted || runId != _runSeq) return;
          trendingCount = latestRes.data.length;
        } catch (_) {
          // Non-blocking enrichment
        }
        _setStep('latest', _StepStatus.done);
      }

      _setStep('synthesize', _StepStatus.active);

      if (searchRes.topicId != null && _appController.user.value != null) {
        _appController.setActiveTopicId(searchRes.topicId);
        _topicsController.loadTopics();
      }

      _setStep('synthesize', _StepStatus.done);

      if (!mounted || runId != _runSeq) return;
      setState(() {
        _result = _AgentRunResult(
          query: q,
          mode: selectedMode,
          articles: searchRes.data,
          trendingOverlapCount: trendingCount,
          topicId: searchRes.topicId,
        );
      });
    } catch (err) {
      if (!mounted || runId != _runSeq) return;
      setState(() {
        _error = err.toString().replaceFirst('Exception: ', '').trim();
      });
    } finally {
      if (mounted && runId == _runSeq) {
        setState(() => _isRunning = false);
      }
    }
  }

  void _resetTask() {
    _runSeq++;
    setState(() {
      _isRunning = false;
      _activeQuery = '';
      _inputController.clear();
      _steps = [];
      _result = null;
      _error = null;
    });
  }

  List<MapEntry<String, int>> _sourceCounts(List<ArticleData> articles) {
    final counts = <String, int>{};
    for (final a in articles) {
      final src = (a.source ?? '').trim();
      if (src.isNotEmpty) {
        counts[src] = (counts[src] ?? 0) + 1;
      }
    }
    final list = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasSessionOutput = _isRunning || _result != null || _error != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.line),
                    ),
                    child: Icon(Icons.psychology_alt_outlined, color: p.badge, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'agent_title'.tr,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'agent_subtitle'.tr,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasSessionOutput) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _resetTask,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text('agent_new_task'.tr),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: p.line),
              const SizedBox(height: 16),

              // Mode selector (1 column on phone, 3 columns on >= 640px)
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 620;
                  final cards = [
                    _modeCard(
                      p: p,
                      mode: AgentMode.briefing,
                      icon: Icons.manage_search_rounded,
                      title: 'agent_mode_briefing'.tr,
                      desc: 'agent_mode_briefing_desc'.tr,
                    ),
                    _modeCard(
                      p: p,
                      mode: AgentMode.verify,
                      icon: Icons.verified_user_outlined,
                      title: 'agent_mode_verify'.tr,
                      desc: 'agent_mode_verify_desc'.tr,
                    ),
                    _modeCard(
                      p: p,
                      mode: AgentMode.trends,
                      icon: Icons.trending_up_rounded,
                      title: 'agent_mode_trends'.tr,
                      desc: 'agent_mode_trends_desc'.tr,
                    ),
                  ];

                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(child: cards[i]),
                        ],
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (int i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        cards[i],
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              // Task Bar
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: p.field,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.line),
                ),
                child: LayoutBuilder(
                  builder: (context, c) {
                    final stacked = c.maxWidth < 520;
                    final field = Row(
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: BrandLogo(size: 20),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _inputController,
                            enabled: !_isRunning,
                            onSubmitted: _runAgent,
                            style: TextStyle(fontSize: 14.5, color: p.ink),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText: 'agent_input_placeholder'.tr,
                              hintStyle: TextStyle(color: p.muted),
                            ),
                          ),
                        ),
                      ],
                    );
                    final runBtn = FilledButton.icon(
                      onPressed: _isRunning
                          ? null
                          : () => _runAgent(_inputController.text),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                        minimumSize: const Size(124, 42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isRunning
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.onAccent,
                              ),
                            )
                          : const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(_isRunning ? 'agent_running'.tr : 'agent_run'.tr),
                    );

                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [field, const SizedBox(height: 8), runBtn],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: field),
                        const SizedBox(width: 8),
                        runBtn,
                      ],
                    );
                  },
                ),
              ),

              // Starter Missions + Saved Topics
              if (!hasSessionOutput) ...[
                const SizedBox(height: 24),
                Text(
                  'agent_missions_label'.tr,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth >= 600 ? 2 : 1;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _missionKeys.map((k) {
                        final mission = k.tr;
                        final width = cols == 2
                            ? (c.maxWidth - 10) / 2
                            : c.maxWidth;
                        return SizedBox(
                          width: width,
                          child: InkWell(
                            onTap: () => _runAgent(mission),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.line),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      mission,
                                      softWrap: true,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        height: 1.4,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.north_east_rounded,
                                    size: 16,
                                    color: p.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                Obx(() {
                  final user = _appController.user.value;
                  final List<TopicItem> topics = _topicsController.topics;
                  if (user == null || topics.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'agent_saved_topics'.tr,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: topics.take(6).map((topic) {
                            final label = topic.displayLabel;
                            return OutlinedButton.icon(
                              onPressed: () => _runAgent(label),
                              icon: Icon(Icons.tag_rounded, size: 14, color: p.muted),
                              label: Text(label, overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  );
                }),
              ],

              // Live Execution Plan
              if (_steps.isNotEmpty) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.psychology_alt_outlined, size: 18, color: p.accent),
                          const SizedBox(width: 8),
                          Text(
                            'agent_execution_plan'.tr,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: p.ink,
                            ),
                          ),
                        ],
                      ),
                      if (_activeQuery.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _activeQuery,
                          softWrap: true,
                          style: TextStyle(fontSize: 12.5, color: p.muted),
                        ),
                      ],
                      const SizedBox(height: 12),
                      for (final step in _steps)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: step.status == _StepStatus.done
                                    ? Icon(Icons.check_circle_outline, size: 17, color: p.accent)
                                    : step.status == _StepStatus.active
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: p.accent,
                                            ),
                                          )
                                        : Icon(Icons.radio_button_unchecked, size: 17, color: p.muted),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  step.labelKey.tr,
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: step.status == _StepStatus.pending
                                        ? p.muted
                                        : p.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              // Error
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.danger.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: p.danger),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          softWrap: true,
                          style: TextStyle(color: p.danger, fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _runAgent(_activeQuery),
                        child: Text('retry'.tr),
                      ),
                    ],
                  ),
                ),
              ],

              // Synthesized Briefing + Sources
              if (_result != null) _buildResultView(p, _result!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeCard({
    required AppPalette p,
    required AgentMode mode,
    required IconData icon,
    required String title,
    required String desc,
  }) {
    final active = _mode == mode;
    return InkWell(
      onTap: _isRunning ? null : () => setState(() => _mode = mode),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: active ? p.accentSoft : p.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? p.accent : p.line,
            width: active ? 1.4 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: active ? p.badge : p.ink),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: active ? p.badge : p.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              desc,
              softWrap: true,
              style: TextStyle(fontSize: 12, height: 1.35, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultView(AppPalette p, _AgentRunResult result) {
    final counts = _sourceCounts(result.articles);
    final summaryText = result.mode == AgentMode.trends
        ? 'agent_summary_trends'.trParams({
            'articles': '${result.articles.length}',
            'sources': '${counts.length}',
            'trending': '${result.trendingOverlapCount}',
          })
        : 'agent_summary_found'.trParams({
            'articles': '${result.articles.length}',
            'sources': '${counts.length}',
            'query': result.query,
          });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BrandLogo(size: 28),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'agent_briefing_heading'.tr,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: p.ink,
                            ),
                          ),
                          Text(
                            '${'agent_articles_count'.trParams({'count': '${result.articles.length}'})} · ${'agent_sources_count'.trParams({'count': '${counts.length}'})}',
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        widget.onContinueInChat(result.query, result.topicId),
                    icon: const Icon(Icons.forum_outlined, size: 16),
                    label: Text('agent_continue_chat'.tr),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: p.line),
              const SizedBox(height: 14),
              Text(
                summaryText,
                softWrap: true,
                style: TextStyle(fontSize: 14.5, height: 1.5, color: p.ink),
              ),
              if (counts.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  result.mode == AgentMode.verify
                      ? counts.map((e) => '${e.key} (${e.value})').join(' · ')
                      : counts.map((e) => e.key).join(' · '),
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: p.muted,
                  ),
                ),
              ],
              if (result.articles.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'agent_key_highlights'.tr,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
                const SizedBox(height: 8),
                for (int i = 0; i < result.articles.take(4).length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${(i + 1).toString().padLeft(2, '0')}.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.badge,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            result.articles[i].title ??
                                result.articles[i].summary ??
                                '',
                            softWrap: true,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: p.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ] else ...[
                const SizedBox(height: 12),
                Text(
                  'agent_no_articles_note'.tr,
                  softWrap: true,
                  style: TextStyle(fontSize: 13.5, color: p.muted),
                ),
              ],
            ],
          ),
        ),
        if (result.articles.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            'agent_sources_heading'.tr,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: result.articles.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: p.line),
              itemBuilder: (_, idx) => ResultTile(
                article: result.articles[idx],
                onTap: () => widget.onOpenArticle(result.articles[idx]),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
