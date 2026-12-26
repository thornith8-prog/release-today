import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/foldable_utils.dart';
import '../core/storage.dart';
import '../core/translations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../utils/article_feed_utils.dart';
import '../widgets/ai_assistant_icon.dart';
import '../widgets/display_ad_slot.dart';
import '../widgets/foldable_two_pane.dart';
import '../widgets/result_tile.dart';
import '../widgets/status_views.dart';
import 'article_detail_screen.dart';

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
  bool _fetchingFirst = false;
  bool _fetchingMore = false;
  int _nextPage = 1;
  int _loadedPages = 0;
  int _firstRequestId = 0;
  String? _error;
  int _lastRecoveryCount = 0;
  String? _lastUserId;
  LanguageCode? _lastLanguage;
  bool _bootstrapped = false;
  ArticleData? _selectedArticle;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_handleScroll);
  }

  void _hydrateFromCache(String? userId, LanguageCode lang) {
    final cached = FeedCacheStorage.readMoreArticles(
      userId: userId,
      language: lang,
    );
    if (cached == null || cached.data.articles.isEmpty) return;
    final cachedArticles = cached.data.articles;
    final nextState = computeNextPageState(
      requestedPage: cached.data.pagination?.page ?? 1,
      pageLimit: _pageLimit,
      incomingCount: cachedArticles.length,
      addedCount: cachedArticles.length,
      pagination: cached.data.pagination,
    );
    _articles = cachedArticles;
    _nextPage = nextState.nextPage;
    _hasMore = nextState.hasMore;
    _loadedPages = 1;
    _isLoading = false;
    _error = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.appState;
    final currentUserId = state.user?.userId;
    final currentLang = state.language;

    if (!_bootstrapped) {
      _bootstrapped = true;
      _lastRecoveryCount = state.onlineRecoveryCount;
      _lastUserId = currentUserId;
      _lastLanguage = currentLang;
      _hydrateFromCache(currentUserId, currentLang);
      final hasCached = _articles.isNotEmpty;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_loadFirst(force: true, silent: hasCached));
        }
      });
      return;
    }

    if (currentLang != _lastLanguage) {
      _lastLanguage = currentLang;
      setState(() {
        _articles = const [];
        _selectedArticle = null;
        _loadedPages = 0;
        _isLoading = true;
        _error = null;
      });
      unawaited(
        _loadFirst(
          force: true,
          silent: false,
          overrideLanguage: currentLang,
        ),
      );
      return;
    }

    if (currentUserId != _lastUserId) {
      _lastUserId = currentUserId;
      final cached = FeedCacheStorage.readMoreArticles(
        userId: currentUserId,
        language: currentLang,
      );
      final cachedList = cached?.data.articles ?? const <ArticleData>[];
      if (cachedList.isNotEmpty && haveArticlesChanged(_articles, cachedList)) {
        setState(() {
          _articles = cachedList;
          _loadedPages = 1;
          _isLoading = false;
        });
      }
      unawaited(_loadFirst(force: true, silent: _articles.isNotEmpty));
    }

    // Auto-recover after reconnecting to the internet
    if (state.onlineRecoveryCount != _lastRecoveryCount) {
      _lastRecoveryCount = state.onlineRecoveryCount;
      if (_articles.isEmpty) {
        unawaited(_loadFirst(force: true, silent: false));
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

  Future<void> _loadFirst({
    required bool force,
    bool silent = false,
    LanguageCode? overrideLanguage,
  }) async {
    final state = context.appStateRead;
    final scopeUserId = state.user?.userId;
    final activeLang = overrideLanguage ?? state.language;
    ApiClient.setLanguage(activeLang.code);

    if (overrideLanguage == null && _articles.isEmpty) {
      final cached = FeedCacheStorage.readMoreArticles(
        userId: scopeUserId,
        language: activeLang,
      );
      final cachedArticles = cached?.data.articles ?? const <ArticleData>[];
      if (cached != null && cachedArticles.isNotEmpty) {
        final nextState = computeNextPageState(
          requestedPage: cached.data.pagination?.page ?? 1,
          pageLimit: _pageLimit,
          incomingCount: cachedArticles.length,
          addedCount: cachedArticles.length,
          pagination: cached.data.pagination,
        );
        setState(() {
          _articles = cachedArticles;
          _nextPage = nextState.nextPage;
          _hasMore = nextState.hasMore;
          _loadedPages = 1;
          _isLoading = false;
          _error = null;
        });
        silent = true;
      }
    }

    if (!force && _articles.isNotEmpty) return;
    if (_fetchingFirst && overrideLanguage == null) return;
    if (!state.isOnline) {
      setState(() {
        _isLoading = false;
        if (_articles.isEmpty) {
          _error = state.t('offline_banner');
        }
      });
      return;
    }

    final reqId = ++_firstRequestId;
    _fetchingFirst = true;
    final isSilentBackground = silent && _articles.isNotEmpty;

    if (!isSilentBackground) {
      setState(() {
        _isLoading = true;
        _error = null;
        _nextPage = 1;
        _hasMore = true;
      });
    }

    try {
      final res = await NewsRepository.latest(
        page: 1,
        limit: _pageLimit,
        explain: true,
        languageCode: activeLang.code,
      );
      if (!mounted || reqId != _firstRequestId) return;
      final incoming = res.data;
      final result = mergeUniqueArticles(const [], incoming);
      final freshPage1 = result.merged;
      final nextState = computeNextPageState(
        requestedPage: 1,
        pageLimit: _pageLimit,
        incomingCount: incoming.length,
        addedCount: result.addedCount,
        pagination: res.pagination,
      );

      if (freshPage1.isNotEmpty) {
        unawaited(
          FeedCacheStorage.writeMoreArticles(
            freshPage1,
            pagination: res.pagination,
            userId: scopeUserId,
            language: activeLang,
          ),
        );
      }

      if (!isSilentBackground || _loadedPages <= 1) {
        final articlesChanged = haveArticlesChanged(_articles, freshPage1);
        setState(() {
          if (articlesChanged) {
            _articles = freshPage1;
          }
          _loadedPages = 1;
          _nextPage = nextState.nextPage;
          _hasMore = nextState.hasMore;
          _error = null;
        });
      } else if (freshPage1.isNotEmpty) {
        final combined = mergeUniqueArticles(freshPage1, _articles).merged;
        if (haveArticlesChanged(_articles, combined)) {
          setState(() {
            _articles = combined;
          });
        }
      }
    } catch (err) {
      if (!mounted || reqId != _firstRequestId) return;
      if (_articles.isEmpty) {
        setState(() {
          _error = err.toString().trim().isNotEmpty
              ? err.toString().trim()
              : 'Failed to load articles.';
        });
      }
    } finally {
      if (reqId == _firstRequestId) {
        _fetchingFirst = false;
      }
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadMore() async {
    final state = context.appStateRead;
    if (_fetchingMore ||
        _isLoading ||
        _isLoadingMore ||
        !_hasMore ||
        !state.isOnline ||
        _articles.isEmpty) {
      return;
    }

    final activeLang = state.language;
    final targetPage = _nextPage < 1 ? 1 : _nextPage;
    _fetchingMore = true;
    setState(() {
      _isLoadingMore = true;
      _error = null;
    });

    try {
      final res = await NewsRepository.latest(
        page: targetPage,
        limit: _pageLimit,
        explain: true,
        languageCode: activeLang.code,
      );
      if (!mounted || state.language != activeLang) return;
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
        if (targetPage > _loadedPages) {
          _loadedPages = targetPage;
        }
        _nextPage = nextState.nextPage;
        _hasMore = nextState.hasMore;
      });
    } catch (err) {
      if (!mounted || state.language != activeLang) return;
      setState(() {
        _error = err.toString().trim().isNotEmpty
            ? err.toString().trim()
            : 'Failed to load more articles.';
      });
    } finally {
      _fetchingMore = false;
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final foldInfo = FoldableLayoutInfo.of(context);
    final isWide = foldInfo.size.width >= 768;
    final useTwoPane = foldInfo.shouldUseTwoPane(minWidth: 920);
    final hPad = isWide
        ? 24.0
        : foldInfo.isCompactCover
            ? 10.0
            : 14.0;
    final showTrailingShortAd = _articles.isNotEmpty && _articles.length < 3;
    final activeArticle = _selectedArticle ??
        (_articles.isNotEmpty ? _articles.first : null);

    bool isSameArticle(ArticleData a, ArticleData? b) {
      if (b == null) return false;
      if (a.id != null && b.id != null) return a.id == b.id;
      if (a.url != null && b.url != null) return a.url == b.url;
      return identical(a, b);
    }

    final feedScroll = RefreshIndicator(
      color: c.accent,
      onRefresh: () async {
        ApiClient.clearGetCache();
        await Future.wait([
          _loadFirst(force: true, silent: true),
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
                          onRetry: () => _loadFirst(force: true, silent: false),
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
                                onPressed: () =>
                                    _loadFirst(force: true, silent: false),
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
                              selected: useTwoPane &&
                                  isSameArticle(article, activeArticle),
                              onTapOverride: useTwoPane
                                  ? () =>
                                      setState(() => _selectedArticle = article)
                                  : null,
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

    if (!useTwoPane) {
      return feedScroll;
    }

    return FoldableTwoPane(
      firstPaneRatio: 0.44,
      flatGap: 16,
      firstPaneTopAlign: false,
      supportTabletop: false,
      firstPane: feedScroll,
      secondPane: activeArticle != null
          ? ArticleDetailScreen(
              article: activeArticle,
              embeddedInSplitPane: true,
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  state.t('no_articles_available'),
                  style: TextStyle(fontSize: 14, color: c.muted),
                ),
              ),
            ),
    );
  }
}
