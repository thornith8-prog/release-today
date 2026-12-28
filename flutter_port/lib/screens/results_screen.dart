import 'package:flutter/material.dart';

import '../core/analytics.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../widgets/chat_page.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({
    super.key,
    this.initialQuery,
    this.topicId,
    this.topicName,
  });

  final String? initialQuery;
  final int? topicId;
  final String? topicName;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  final List<ChatTurn> _turns = [];
  int? _activeTopicId;
  String? _activeTopicName;
  bool _isSearching = false;
  bool _hasOlderEntries = false;
  bool _loadingOlderEntries = false;
  int _entriesOffset = 0;
  int _turnCounter = 0;
  int _lastRecoveryCount = 0;

  static const int _entriesPageSize = 10;

  @override
  void initState() {
    super.initState();
    _activeTopicId = widget.topicId;
    _activeTopicName = widget.topicName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _lastRecoveryCount = context.appStateRead.onlineRecoveryCount;
      _bootstrap();
    });
  }

  @override
  void didUpdateWidget(covariant ResultsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.topicId != widget.topicId ||
        oldWidget.initialQuery != widget.initialQuery) {
      _turns.clear();
      _activeTopicId = widget.topicId;
      _activeTopicName = widget.topicName;
      _entriesOffset = 0;
      _hasOlderEntries = false;
      _bootstrap();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final recovery = context.appState.onlineRecoveryCount;
    if (recovery != _lastRecoveryCount) {
      _lastRecoveryCount = recovery;
      final failed = _turns.where((t) => t.error != null).toList();
      if (failed.isNotEmpty) {
        _retryTurn(failed.last);
      } else if (_turns.isEmpty) {
        _bootstrap();
      }
    }
  }

  Future<void> _bootstrap() async {
    if (_activeTopicId != null) {
      await _loadTopicEntries(reset: true);
    } else if (widget.initialQuery != null &&
        widget.initialQuery!.trim().isNotEmpty) {
      await _runSearch(widget.initialQuery!.trim());
    }
  }

  Future<void> _loadTopicEntries({required bool reset}) async {
    final topicId = _activeTopicId;
    if (topicId == null) return;
    if (!reset && (_loadingOlderEntries || !_hasOlderEntries)) return;

    setState(() {
      if (reset) {
        _isSearching = true;
      } else {
        _loadingOlderEntries = true;
      }
    });

    try {
      final offset = reset ? 0 : _entriesOffset;
      final res = await TopicRepository.entries(
        topicId: topicId,
        limit: _entriesPageSize,
        offset: offset,
      );
      if (!mounted) return;
      final data = res.data;
      final items = data?.items ?? const <TopicEntryItem>[];
      final builtTurns = <ChatTurn>[];

      if (items.isNotEmpty) {
        for (final item in items.reversed) {
          builtTurns.add(
            ChatTurn(
              id: 'entry:${item.id ?? ++_turnCounter}',
              prompt: (item.prompt ?? data?.topicName ?? 'Topic').trim(),
              timestamp: item.createdAt ?? '',
              articles: item.results,
            ),
          );
        }
      } else if (data != null && data.entries.isNotEmpty) {
        builtTurns.add(
          ChatTurn(
            id: 'topic:$topicId',
            prompt: (data.topicName ?? _activeTopicName ?? 'Topic').trim(),
            timestamp: '',
            articles: data.entries,
          ),
        );
      }

      setState(() {
        _activeTopicName = data?.topicName ?? _activeTopicName;
        if (reset) {
          _turns
            ..clear()
            ..addAll(builtTurns);
        } else {
          _turns.insertAll(0, builtTurns);
        }
        _entriesOffset = offset + items.length;
        final total = data?.total ?? _entriesOffset;
        _hasOlderEntries = _entriesOffset < total && items.isNotEmpty;
      });
    } catch (e) {
      if (!mounted) return;
      if (_turns.isEmpty) {
        setState(() {
          _turns.add(
            ChatTurn(
              id: 'err:${++_turnCounter}',
              prompt: _activeTopicName ?? 'Topic',
              timestamp: '',
              articles: const [],
              error: e.toString(),
            ),
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSearching = false;
          _loadingOlderEntries = false;
        });
      }
    }
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    AppAnalytics.trackSearch(trimmed);

    final turnId = 'search:${++_turnCounter}';
    setState(() {
      _isSearching = true;
      _turns.add(
        ChatTurn(
          id: turnId,
          prompt: trimmed,
          timestamp: DateTime.now().toIso8601String(),
          articles: const [],
          isLoading: true,
        ),
      );
    });

    final isSignedIn = context.appStateRead.isAuthenticated;
    final requestTopicId = isSignedIn ? _activeTopicId : 0;

    try {
      final res = await NewsRepository.search(
        query: trimmed,
        limit: 20,
        topicId: requestTopicId,
      );
      if (!mounted) return;
      final nextTopicId =
          isSignedIn ? (res.topicId ?? _activeTopicId) : _activeTopicId;
      final isNewTopic = isSignedIn && _activeTopicId == null && nextTopicId != null;

      setState(() {
        if (isSignedIn) {
          _activeTopicId = nextTopicId;
        }
        _activeTopicName ??= trimmed;
        final idx = _turns.indexWhere((t) => t.id == turnId);
        if (idx != -1) {
          _turns[idx] = _turns[idx].copyWith(
            articles: res.data,
            isLoading: false,
            clearError: true,
          );
        }
      });

      if (isNewTopic) {
        context.appStateRead.loadTopics(reset: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final idx = _turns.indexWhere((t) => t.id == turnId);
        if (idx != -1) {
          _turns[idx] = _turns[idx].copyWith(
            isLoading: false,
            error: e.toString(),
          );
        }
      });
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _retryTurn(ChatTurn turn) async {
    if (turn.id.startsWith('err:') && _activeTopicId != null) {
      await _loadTopicEntries(reset: true);
      return;
    }
    setState(() {
      _turns.removeWhere((t) => t.id == turn.id);
    });
    await _runSearch(turn.prompt);
  }

  @override
  Widget build(BuildContext context) {
    return ChatPage(
      turns: _turns,
      topicTitle: _activeTopicName ?? widget.initialQuery,
      isSearching: _isSearching,
      hasOlderEntries: _hasOlderEntries,
      loadingOlderEntries: _loadingOlderEntries,
      onLoadOlderEntries: () => _loadTopicEntries(reset: false),
      onSubmitFollowUp: _runSearch,
      onRetryTurn: _retryTurn,
    );
  }
}
