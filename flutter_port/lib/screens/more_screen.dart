import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../utils/article_feed_utils.dart';
import '../widgets/ai_assistant_icon.dart';
import '../widgets/display_ad_slot.dart';
import '../widgets/result_tile.dart';
import '../widgets/status_views.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  static const int _pageLimit = 10;

  final ScrollController _scrollCtrl = ScrollController();

  List<ArticleData> _articles = const [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  bool _fetching = false;
  int _nextPage = 1;
  String? _error;
  int _lastRecoveryCount = 0;
  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_handleScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.appState;

    if (!_bootstrapped) {
      _bootstrapped = true;
      _lastRecoveryCount = state.onlineRecoveryCount;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadFirst(force: true));
      });
      return;
    }

    // Auto-recover after reconnecting to the internet
    if (state.onlineRecoveryCount != _lastRecoveryCount) {
      _lastRecoveryCount = state.onlineRecoveryCount;
      if (_articles.isEmpty) {
        unawaited(_loadFirst(force: true));
      } else if (_error != null) {
        unawaited(_loadMore());
      }
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_handleScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollCtrl.hasClients || _error != null) return;
    final pos = _scrollCtrl.position;
    if (pos.maxScrollExtent > 0 && (pos.maxScrollExtent - pos.pixels) <= 240) {
      unawaited(_loadMore());
    }
  }

  Future<void> _loadFirst({required bool force}) async {
    final state = context.appStateRead;
    if (!force && _articles.isNotEmpty) return;
    if (_fetching) return;
    if (!state.isOnline) {
      setState(() {
        _isLoading = false;
        if (_articles.isEmpty) {
          _error = state.t('offline_banner');
        }
      });
      return;
    }

    _fetching = true;
    setState(() {
      _isLoading = true;
      _error = null;
      _nextPage = 1;
      _hasMore = true;
    });

    try {
      final res = await NewsRepository.latest(
        page: 1,
        limit: _pageLimit,
        explain: true,
      );
      if (!mounted) return;
      final incoming = res.data;
      final result = mergeUniqueArticles(const [], incoming);
      final nextState = computeNextPageState(
        requestedPage: 1,
        pageLimit: _pageLimit,
        incomingCount: incoming.length,
        addedCount: result.addedCount,
        pagination: res.pagination,
      );
      setState(() {
        _articles = result.merged;
        _nextPage = nextState.nextPage;
        _hasMore = nextState.hasMore;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString().trim().isNotEmpty
            ? err.toString().trim()
            : 'Failed to load articles.';
      });
    } finally {
      _fetching = false;
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadMore() async {
    final state = context.appStateRead;
    if (_fetching ||
        _isLoading ||
        _isLoadingMore ||
        !_hasMore ||
        !state.isOnline ||
        _articles.isEmpty) {
      return;
    }

    final targetPage = _nextPage < 1 ? 1 : _nextPage;
    _fetching = true;
    setState(() {
      _isLoadingMore = true;
      _error = null;
    });

    try {
      final res = await NewsRepository.latest(
        page: targetPage,
        limit: _pageLimit,
        explain: true,
      );
      if (!mounted) return;
      final incoming = res.data;
      final result = mergeUniqueArticles(_articles, incoming);
      final nextState = computeNextPageState(
        requestedPage: targetPage,
        pageLimit: _pageLimit,
        incomingCount: incoming.length,
        addedCount: result.addedCount,
        pagination: res.pagination,
      );
      setState(() {
        if (result.addedCount > 0) {
          _articles = result.merged;
        }
        _nextPage = nextState.nextPage;
        _hasMore = nextState.hasMore;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString().trim().isNotEmpty
            ? err.toString().trim()
            : 'Failed to load more articles.';
      });
    } finally {
      _fetching = false;
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final isWide = MediaQuery.sizeOf(context).width >= 768;

    final hPad = isWide ? 24.0 : 14.0;
    final showTrailingShortAd = _articles.isNotEmpty && _articles.length < 3;

    return RefreshIndicator(
      color: c.accent,
      onRefresh: () async {
        ApiClient.clearGetCache();
        await Future.wait([
          _loadFirst(force: true),
          state.refreshAds(silent: true),
        ]);
      },
      child: CustomScrollView(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 0),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed:
                                state.canGoBack ? state.goBack : state.goHome,
                            icon: Icon(Icons.arrow_back_rounded, color: c.ink),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: c.accent.withAlpha(70),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: AiAssistantIcon(size: 18, color: c.accent),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              state.t('more_news'),
                              style: TextStyle(
                                fontSize: isWide ? 24 : 20,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          if (_error != null && _articles.isNotEmpty)
                            TextButton.icon(
                              onPressed: _isLoadingMore ? null : _loadMore,
                              icon: Icon(Icons.refresh_rounded,
                                  size: 16, color: c.badge),
                              label: Text(
                                state.t('retry'),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: c.badge,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const DisplayAdSlot(
                        placement: AdPlacementArea.homeBanner,
                      ),
                      const SizedBox(height: 12),
                      if (_isLoading && _articles.isEmpty)
                        const ShimmerResultList(count: 6)
                      else if (_error != null && _articles.isEmpty)
                        ErrorView(
                          message: _error!,
                          onRetry: () => _loadFirst(force: true),
                        )
                      else if (_articles.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 40,
                            horizontal: 20,
                          ),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.line),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.article_outlined,
                                size: 42,
                                color: c.muted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                state.t('no_articles_available'),
                                style: TextStyle(fontSize: 14, color: c.ink),
                              ),
                              const SizedBox(height: 12),
                              TextButton.icon(
                                onPressed: () => _loadFirst(force: true),
                                icon: Icon(Icons.refresh_rounded,
                                    size: 16, color: c.badge),
                                label: Text(
                                  state.t('retry'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: c.badge,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          if (_articles.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              sliver: SliverList.builder(
                itemCount: _articles.length,
                itemBuilder: (context, idx) {
                  final article = _articles[idx];
                  final showInlineAd = (idx + 1) % 3 == 0;
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ResultTile(
                              article: article,
                              streamKey:
                                  'more:${article.id ?? article.url ?? idx}',
                              animateStream: false,
                            ),
                          ),
                          if (showInlineAd)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: InFeedAdUnit(occurrenceIndex: idx ~/ 3),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          SliverPadding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 32),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showTrailingShortAd)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: InFeedAdUnit(occurrenceIndex: 0),
                        ),
                      if (_isLoadingMore && _articles.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: SizedBox(
                              width: 26,
                              height: 26,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: c.accent,
                              ),
                            ),
                          ),
                        ),
                      if (_error != null &&
                          _articles.isNotEmpty &&
                          !_isLoadingMore)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.line),
                          ),
                          child: Column(
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: c.muted),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _loadMore,
                                icon: Icon(Icons.refresh_rounded,
                                    size: 16, color: c.badge),
                                label: Text(
                                  state.t('retry'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.badge,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
