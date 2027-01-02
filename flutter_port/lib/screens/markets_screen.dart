import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/foldable_utils.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/market_utils.dart';
import '../widgets/animations.dart';
import '../widgets/article_image.dart';
import '../widgets/market_history_chart.dart';

enum _MarketTab { overview, gold, crypto, fx }

enum _CryptoSortKey { marketCap, price, change, volume }

class MarketsScreen extends StatefulWidget {
  const MarketsScreen({super.key});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  _MarketTab _activeTab = _MarketTab.overview;
  GoldMarketScope _goldScope = GoldMarketScope.all;
  MarketNewsLang _newsLang = MarketNewsLang.all;
  String _filterQuery = '';
  final TextEditingController _filterCtrl = TextEditingController();

  _CryptoSortKey _sortKey = _CryptoSortKey.marketCap;
  bool _sortDesc = true;

  bool _loading = true;
  bool _refreshing = false;
  String? _error;

  List<GoldPriceItem> _goldLatest = const [];
  List<CryptoPriceItem> _cryptoLatest = const [];
  List<ExchangeRateItem> _fxLatest = const [];

  List<MarketNewsArticle> _goldNews = const [];
  List<MarketNewsArticle> _cryptoNews = const [];
  List<MarketNewsArticle> _fxNews = const [];

  String? _selectedCryptoSymbol;
  GoldPriceItem? _selectedGold;
  ExchangeRateItem? _selectedFx;

  List<MarketHistoryPoint> _historyPoints = const [];
  bool _historyLoading = false;
  String _historyTitle = '';
  String? _historySubtitle;
  String Function(double?) _historyFormatter = formatUsd;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
  }

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool isRefresh = false}) async {
    if (isRefresh) {
      setState(() {
        _refreshing = true;
        _error = null;
      });
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    var anySucceeded = false;

    Future<T?> safeFetch<T>(Future<T> future) async {
      try {
        final result = await future;
        anySucceeded = true;
        return result;
      } catch (_) {
        return null;
      }
    }

    final goldFuture = safeFetch(MarketsRepository.goldLatest(market: _goldScope));
    final cryptoFuture = safeFetch(MarketsRepository.cryptoLatest());
    final fxFuture = safeFetch(MarketsRepository.exchangeRatesLatest());
    final goldNewsFuture = safeFetch(MarketsRepository.goldNews(hours: 72, limit: 20));
    final cryptoNewsFuture = safeFetch(
      MarketsRepository.cryptoNews(lang: _newsLang, hours: 72, limit: 20),
    );
    final fxNewsFuture = safeFetch(
      MarketsRepository.exchangeRatesNews(lang: _newsLang, hours: 72, limit: 20),
    );

    final results = await Future.wait<Object?>([
      goldFuture,
      cryptoFuture,
      fxFuture,
      goldNewsFuture,
      cryptoNewsFuture,
      fxNewsFuture,
    ]);

    if (!mounted) return;

    final nextGold = (results[0] as List<GoldPriceItem>?) ?? _goldLatest;
    final nextCryptoRaw = (results[1] as List<CryptoPriceItem>?) ?? _cryptoLatest;
    final nextCrypto = sortCryptoByMarketCap(nextCryptoRaw);
    final nextFx = (results[2] as List<ExchangeRateItem>?) ?? _fxLatest;
    final nextGoldNews = (results[3] as List<MarketNewsArticle>?) ?? _goldNews;
    final nextCryptoNews =
        (results[4] as List<MarketNewsArticle>?) ?? _cryptoNews;
    final nextFxNews = (results[5] as List<MarketNewsArticle>?) ?? _fxNews;

    setState(() {
      _goldLatest = nextGold;
      _cryptoLatest = nextCrypto;
      _fxLatest = nextFx;
      _goldNews = nextGoldNews;
      _cryptoNews = nextCryptoNews;
      _fxNews = nextFxNews;
      _loading = false;
      _refreshing = false;
      if (!anySucceeded) {
        _error = 'markets_load_failed';
      }

      if (_selectedCryptoSymbol == null && nextCrypto.isNotEmpty) {
        _selectedCryptoSymbol = nextCrypto.first.symbol;
      }
      if (_selectedGold == null && nextGold.isNotEmpty) {
        _selectedGold = nextGold.first;
      }
      if (_selectedFx == null && nextFx.isNotEmpty) {
        _selectedFx = nextFx.first;
      }
    });

    if (_activeTab == _MarketTab.crypto && _selectedCryptoSymbol != null) {
      unawaited(_loadCryptoHistory(_selectedCryptoSymbol!));
    } else if (_activeTab == _MarketTab.gold && _selectedGold != null) {
      unawaited(_loadGoldHistory(_selectedGold!));
    } else if (_activeTab == _MarketTab.fx && _selectedFx != null) {
      unawaited(_loadFxHistory(_selectedFx!));
    }
  }

  Future<void> _reloadGoldForScope(GoldMarketScope scope) async {
    setState(() {
      _goldScope = scope;
      _selectedGold = null;
    });
    try {
      final list = await MarketsRepository.goldLatest(market: scope);
      if (!mounted) return;
      setState(() {
        _goldLatest = list;
        _selectedGold = list.isNotEmpty ? list.first : null;
      });
      if (_selectedGold != null) {
        unawaited(_loadGoldHistory(_selectedGold!));
      } else {
        setState(() => _historyPoints = const []);
      }
    } catch (_) {
      // Keep current list on transient error
    }
  }

  Future<void> _reloadNewsForLang(MarketNewsLang lang) async {
    setState(() => _newsLang = lang);
    final cryptoNewsF = MarketsRepository.cryptoNews(lang: lang, hours: 72, limit: 20)
        .catchError((_) => _cryptoNews);
    final fxNewsF = MarketsRepository.exchangeRatesNews(lang: lang, hours: 72, limit: 20)
        .catchError((_) => _fxNews);
    final res = await Future.wait([cryptoNewsF, fxNewsF]);
    if (!mounted) return;
    setState(() {
      _cryptoNews = res[0];
      _fxNews = res[1];
    });
  }

  Future<void> _loadCryptoHistory(String symbol) async {
    final match = _cryptoLatest.where((e) => e.symbol == symbol).toList();
    final label = match.isNotEmpty && (match.first.name ?? '').isNotEmpty
        ? '${match.first.name} ($symbol)'
        : symbol;
    setState(() {
      _selectedCryptoSymbol = symbol;
      _historyLoading = true;
      _historyTitle = label;
      _historySubtitle = 'USD · 72h';
      _historyFormatter = formatUsd;
    });
    try {
      final raw = await MarketsRepository.cryptoHistory(
        symbol: symbol,
        hours: 72,
        limit: 200,
      );
      if (!mounted || _selectedCryptoSymbol != symbol) return;
      setState(() {
        _historyPoints = buildCryptoHistorySeries(raw);
        _historyLoading = false;
      });
    } catch (_) {
      if (!mounted || _selectedCryptoSymbol != symbol) return;
      setState(() {
        _historyPoints = const [];
        _historyLoading = false;
      });
    }
  }

  Future<void> _loadGoldHistory(GoldPriceItem item) async {
    final label = (item.itemName ?? '').isNotEmpty
        ? item.itemName!
        : 'Gold ${item.purity ?? ''}'.trim();
    final currency = item.currency;
    setState(() {
      _selectedGold = item;
      _historyLoading = true;
      _historyTitle = label;
      _historySubtitle =
          '${formatSourceLabel(item.sourceName)}${item.unit.isNotEmpty ? ' · ${item.unit}' : ''}';
      _historyFormatter = (v) => formatCurrencyAmount(v, currency);
    });
    try {
      final raw = await MarketsRepository.goldHistory(
        market: item.market == 'cambodia'
            ? GoldMarketScope.cambodia
            : GoldMarketScope.world,
        sourceName: item.sourceName,
        purity: item.purity,
        unit: item.unit.isNotEmpty ? item.unit : null,
        hours: 72,
        limit: 200,
      );
      if (!mounted || _selectedGold?.identityKey != item.identityKey) return;
      setState(() {
        _historyPoints = buildGoldHistorySeries(raw);
        _historyLoading = false;
      });
    } catch (_) {
      if (!mounted || _selectedGold?.identityKey != item.identityKey) return;
      setState(() {
        _historyPoints = const [];
        _historyLoading = false;
      });
    }
  }

  Future<void> _loadFxHistory(ExchangeRateItem item) async {
    setState(() {
      _selectedFx = item;
      _historyLoading = true;
      _historyTitle = item.pairLabel;
      _historySubtitle = formatSourceLabel(item.sourceName);
      _historyFormatter = formatRate;
    });
    try {
      final raw = await MarketsRepository.exchangeRatesHistory(
        sourceName: item.sourceName,
        baseCurrency: item.baseCurrency,
        targetCurrency: item.targetCurrency,
        hours: 72,
        limit: 200,
      );
      if (!mounted || _selectedFx?.pairLabel != item.pairLabel) return;
      setState(() {
        _historyPoints = buildExchangeRateHistorySeries(raw);
        _historyLoading = false;
      });
    } catch (_) {
      if (!mounted || _selectedFx?.pairLabel != item.pairLabel) return;
      setState(() {
        _historyPoints = const [];
        _historyLoading = false;
      });
    }
  }

  void _selectTab(_MarketTab tab) {
    if (tab == _activeTab) return;
    setState(() => _activeTab = tab);
    if (tab == _MarketTab.crypto && _selectedCryptoSymbol != null) {
      unawaited(_loadCryptoHistory(_selectedCryptoSymbol!));
    } else if (tab == _MarketTab.gold && _selectedGold != null) {
      unawaited(_loadGoldHistory(_selectedGold!));
    } else if (tab == _MarketTab.fx && _selectedFx != null) {
      unawaited(_loadFxHistory(_selectedFx!));
    }
  }

  void _toggleCryptoSort(_CryptoSortKey key) {
    setState(() {
      if (_sortKey == key) {
        _sortDesc = !_sortDesc;
      } else {
        _sortKey = key;
        _sortDesc = true;
      }
    });
  }

  List<CryptoPriceItem> get _filteredSortedCrypto {
    final q = _filterQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<CryptoPriceItem>.from(_cryptoLatest)
        : _cryptoLatest.where((item) {
            return item.symbol.toLowerCase().contains(q) ||
                (item.name ?? '').toLowerCase().contains(q) ||
                item.sourceName.toLowerCase().contains(q);
          }).toList();

    filtered.sort((a, b) {
      double va;
      double vb;
      switch (_sortKey) {
        case _CryptoSortKey.price:
          va = a.priceUsd ?? -1;
          vb = b.priceUsd ?? -1;
          break;
        case _CryptoSortKey.change:
          va = a.change24hPct ?? -999999;
          vb = b.change24hPct ?? -999999;
          break;
        case _CryptoSortKey.volume:
          va = a.volume24hUsd ?? -1;
          vb = b.volume24hUsd ?? -1;
          break;
        case _CryptoSortKey.marketCap:
          va = a.marketCapUsd ?? -1;
          vb = b.marketCapUsd ?? -1;
          break;
      }
      final cmp = _sortDesc ? vb.compareTo(va) : va.compareTo(vb);
      return cmp != 0 ? cmp : a.symbol.compareTo(b.symbol);
    });
    return filtered;
  }

  List<ExchangeRateItem> get _filteredFx {
    final q = _filterQuery.trim().toLowerCase();
    if (q.isEmpty) return _fxLatest;
    return _fxLatest.where((item) {
      return item.pairLabel.toLowerCase().contains(q) ||
          item.baseCurrency.toLowerCase().contains(q) ||
          item.targetCurrency.toLowerCase().contains(q) ||
          item.sourceName.toLowerCase().contains(q);
    }).toList();
  }

  List<MarketNewsArticle> get _activeNews {
    switch (_activeTab) {
      case _MarketTab.gold:
        return mergeMarketNews([_goldNews]);
      case _MarketTab.crypto:
        return mergeMarketNews([_cryptoNews]);
      case _MarketTab.fx:
        return mergeMarketNews([_fxNews]);
      case _MarketTab.overview:
        return mergeMarketNews([_goldNews, _cryptoNews, _fxNews]);
    }
  }

  String? get _latestTimestamp => getLatestMarketTimestamp([
        ..._goldLatest.map((e) => e.quotedAt ?? e.scrapedAt),
        ..._cryptoLatest.map((e) => e.quotedAt ?? e.scrapedAt),
        ..._fxLatest.map((e) => e.quotedAt ?? e.scrapedAt),
      ]);

  Future<void> _openExternalUrl(String? rawUrl) async {
    final safe = toSafeHttpUrl(rawUrl);
    if (safe == null) return;
    final uri = Uri.tryParse(safe);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      context.appState.showToast(
        context.appState.t('could_not_open_link'),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final fold = FoldableLayoutInfo.of(context);
    final hPad = fold.isCompactCover ? 14.0 : 22.0;

    return RefreshIndicator(
      color: c.accent,
      onRefresh: () => _loadAll(isRefresh: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(c, state),
                const SizedBox(height: 18),
                _buildTabBar(c, state),
                const SizedBox(height: 20),

                if (_error != null &&
                    _goldLatest.isEmpty &&
                    _cryptoLatest.isEmpty &&
                    _fxLatest.isEmpty)
                  _buildErrorCard(c, state)
                else ...[
                  if (_activeTab == _MarketTab.overview)
                    _buildOverviewSection(c, state),
                  if (_activeTab == _MarketTab.gold)
                    _buildGoldSection(c, state),
                  if (_activeTab == _MarketTab.crypto)
                    _buildCryptoSection(c, state),
                  if (_activeTab == _MarketTab.fx) _buildFxSection(c, state),
                  const SizedBox(height: 28),
                  _buildNewsSection(c, state),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppColors c, AppState state) {
    final updated = formatMarketTimestamp(_latestTimestamp);
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.t('markets_title'),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: c.ink,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                state.t('markets_subtitle'),
                style: TextStyle(
                  fontSize: 13.5,
                  color: c.muted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (updated.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  state.t('markets_updated', {'time': updated}),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
            OutlinedButton.icon(
              onPressed:
                  _refreshing ? null : () => _loadAll(isRefresh: true),
              icon: _refreshing
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: c.muted,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded, size: 17),
              label: Text(
                _refreshing
                    ? state.t('markets_refreshing')
                    : state.t('markets_refresh'),
                style: const TextStyle(fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.ink,
                side: BorderSide(color: c.line),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTabBar(AppColors c, AppState state) {
    final tabs = <(_MarketTab, String, IconData)>[
      (_MarketTab.overview, state.t('markets_tab_overview'), Icons.dashboard_outlined),
      (_MarketTab.gold, state.t('markets_tab_gold'), Icons.workspace_premium_outlined),
      (_MarketTab.crypto, state.t('markets_tab_crypto'), Icons.currency_bitcoin_rounded),
      (_MarketTab.fx, state.t('markets_tab_fx'), Icons.currency_exchange_rounded),
    ];

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: tabs.map((entry) {
            final tab = entry.$1;
            final label = entry.$2;
            final icon = entry.$3;
            final active = _activeTab == tab;
            return InkWell(
              onTap: () => _selectTab(tab),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: active ? c.accent : Colors.transparent,
                      width: 2.2,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: active ? c.accent : c.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? c.ink : c.muted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildErrorCard(AppColors c, AppState state) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, size: 32, color: c.muted),
          const SizedBox(height: 10),
          Text(
            state.t('markets_load_failed'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: c.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _loadAll(),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(state.t('retry')),
            style: FilledButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewSection(AppColors c, AppState state) {
    if (_loading) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 720;
          if (!isWide) {
            return const Column(
              children: [
                ShimmerBox(height: 132, borderRadius: BorderRadius.all(Radius.circular(14))),
                SizedBox(height: 14),
                ShimmerBox(height: 132, borderRadius: BorderRadius.all(Radius.circular(14))),
                SizedBox(height: 14),
                ShimmerBox(height: 132, borderRadius: BorderRadius.all(Radius.circular(14))),
              ],
            );
          }
          return const Row(
            children: [
              Expanded(child: ShimmerBox(height: 132, borderRadius: BorderRadius.all(Radius.circular(14)))),
              SizedBox(width: 14),
              Expanded(child: ShimmerBox(height: 132, borderRadius: BorderRadius.all(Radius.circular(14)))),
              SizedBox(width: 14),
              Expanded(child: ShimmerBox(height: 132, borderRadius: BorderRadius.all(Radius.circular(14)))),
            ],
          );
        },
      );
    }

    final topGold = _goldLatest.isNotEmpty ? _goldLatest.first : null;
    final topCrypto = _cryptoLatest.isNotEmpty ? _cryptoLatest.first : null;
    final topFx = _fxLatest.isNotEmpty ? _fxLatest.first : null;

    final cards = [
      _SnapshotCard(
        title: state.t('markets_tab_gold'),
        meta: topGold != null
            ? '${formatSourceLabel(topGold.sourceName)} · ${topGold.unit}'
            : state.t('markets_articles_count', {'count': _goldNews.length}),
        headline: topGold != null
            ? formatCurrencyAmount(topGold.primaryPrice, topGold.currency)
            : '—',
        subtext: topGold != null
            ? (topGold.itemName ?? topGold.purity ?? state.t('markets_market_world'))
            : state.t('markets_gold_empty_title'),
        accentColor: c.xmasGold,
        icon: Icons.workspace_premium_outlined,
        onTap: () => _selectTab(_MarketTab.gold),
      ),
      _SnapshotCard(
        title: state.t('markets_tab_crypto'),
        meta: topCrypto != null
            ? '${topCrypto.symbol} · ${state.t('markets_assets_count', {'count': _cryptoLatest.length})}'
            : state.t('markets_articles_count', {'count': _cryptoNews.length}),
        headline: topCrypto != null ? formatUsd(topCrypto.priceUsd) : '—',
        subtext: topCrypto != null ? formatKhr(topCrypto.priceKhr) : state.t('markets_crypto_empty_title'),
        changePct: topCrypto?.change24hPct,
        accentColor: c.aiCyan,
        icon: Icons.currency_bitcoin_rounded,
        onTap: () => _selectTab(_MarketTab.crypto),
      ),
      _SnapshotCard(
        title: state.t('markets_tab_fx'),
        meta: topFx != null
            ? '${formatSourceLabel(topFx.sourceName)} · ${state.t('markets_pairs_count', {'count': _fxLatest.length})}'
            : state.t('markets_articles_count', {'count': _fxNews.length}),
        headline: topFx != null ? formatRate(topFx.primaryRate) : '—',
        subtext: topFx != null ? topFx.pairLabel : state.t('markets_fx_empty_title'),
        accentColor: c.accent,
        icon: Icons.currency_exchange_rounded,
        onTap: () => _selectTab(_MarketTab.fx),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 780) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[1]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[2]),
                  ],
                ),
              );
            }
            return Column(
              children: [
                cards[0],
                const SizedBox(height: 12),
                cards[1],
                const SizedBox(height: 12),
                cards[2],
              ],
            );
          },
        ),
        if (_cryptoLatest.isNotEmpty) ...[
          const SizedBox(height: 22),
          _buildCryptoTableCard(c, state, _cryptoLatest.take(6).toList(), compact: true),
        ],
      ],
    );
  }

  Widget _buildGoldSection(AppColors c, AppState state) {
    final scopes = <(GoldMarketScope, String)>[
      (GoldMarketScope.all, state.t('markets_all')),
      (GoldMarketScope.world, state.t('markets_market_world')),
      (GoldMarketScope.cambodia, state.t('markets_market_cambodia')),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: scopes.map((entry) {
            final active = _goldScope == entry.$1;
            return ChoiceChip(
              label: Text(entry.$2),
              selected: active,
              onSelected: (_) => _reloadGoldForScope(entry.$1),
              selectedColor: c.accentSoft,
              backgroundColor: c.card,
              side: BorderSide(color: active ? c.accent : c.line),
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? c.accent : c.ink,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              showCheckmark: false,
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const ShimmerBox(
            height: 200,
            borderRadius: BorderRadius.all(Radius.circular(14)),
          )
        else if (_goldLatest.isEmpty)
          _EmptyMarketCard(
            icon: Icons.workspace_premium_outlined,
            title: state.t('markets_gold_empty_title'),
            description: state.t('markets_gold_empty_desc'),
          )
        else ...[
          MarketHistoryChart(
            title: _historyTitle.isNotEmpty
                ? _historyTitle
                : state.t('markets_history_title'),
            subtitle: _historySubtitle,
            points: _historyPoints,
            loading: _historyLoading,
            emptyText: state.t('markets_history_empty'),
            singlePointText: state.t('markets_history_single_point'),
            highLabel: state.t('markets_history_high'),
            lowLabel: state.t('markets_history_low'),
            latestLabel: state.t('markets_history_latest'),
            changeLabel: state.t('markets_history_change'),
            formatValue: _historyFormatter,
          ),
          const SizedBox(height: 16),
          ..._goldLatest.map((item) {
            final selected = _selectedGold?.identityKey == item.identityKey;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _loadGoldHistory(item),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected ? c.accentSoft : c.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: selected ? c.accent : c.line),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.itemName ?? 'Gold ${item.purity ?? ''}'.trim(),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                formatSourceLabel(item.sourceName),
                                item.market == 'cambodia'
                                    ? state.t('markets_market_cambodia')
                                    : state.t('markets_market_world'),
                                if ((item.purity ?? '').isNotEmpty) item.purity!,
                                if (item.unit.isNotEmpty) item.unit,
                              ].join(' · '),
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatCurrencyAmount(item.primaryPrice, item.currency),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                              fontFamily: AppTheme.monoFontFamily,
                              fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (item.priceUsdPerGram != null)
                            Text(
                              '${formatUsd(item.priceUsdPerGram)} / g',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.muted,
                                fontFamily: AppTheme.monoFontFamily,
                                fontFamilyFallback:
                                    AppTheme.monoFontFamilyFallback,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildCryptoSection(AppColors c, AppState state) {
    final rows = _filteredSortedCrypto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MarketHistoryChart(
          title: _historyTitle.isNotEmpty
              ? _historyTitle
              : state.t('markets_history_title'),
          subtitle: _historySubtitle,
          points: _historyPoints,
          loading: _historyLoading,
          emptyText: state.t('markets_history_empty'),
          singlePointText: state.t('markets_history_single_point'),
          highLabel: state.t('markets_history_high'),
          lowLabel: state.t('markets_history_low'),
          latestLabel: state.t('markets_history_latest'),
          changeLabel: state.t('markets_history_change'),
          formatValue: _historyFormatter,
        ),
        const SizedBox(height: 16),
        _buildFilterField(c, state),
        const SizedBox(height: 12),
        if (_loading)
          const ShimmerBox(
            height: 220,
            borderRadius: BorderRadius.all(Radius.circular(14)),
          )
        else if (rows.isEmpty)
          _EmptyMarketCard(
            icon: Icons.currency_bitcoin_rounded,
            title: state.t('markets_crypto_empty_title'),
            description: state.t('markets_crypto_empty_desc'),
          )
        else
          _buildCryptoTableCard(c, state, rows, compact: false),
      ],
    );
  }

  Widget _buildCryptoTableCard(
    AppColors c,
    AppState state,
    List<CryptoPriceItem> rows, {
    required bool compact,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  state.t('markets_tab_crypto'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                Text(
                  compact
                      ? state.t('markets_assets_count', {'count': _cryptoLatest.length})
                      : state.t('markets_select_asset'),
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          Divider(color: c.line, height: 1),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 40,
              dataRowMinHeight: 54,
              dataRowMaxHeight: 60,
              columnSpacing: 22,
              horizontalMargin: 16,
              dividerThickness: 0.6,
              showCheckboxColumn: false,
              columns: [
                DataColumn(label: _tableHeader(c, state.t('markets_col_asset'))),
                DataColumn(
                  numeric: true,
                  onSort: (_, __) => _toggleCryptoSort(_CryptoSortKey.price),
                  label: _tableHeader(c, state.t('markets_col_price_usd')),
                ),
                DataColumn(
                  numeric: true,
                  label: _tableHeader(c, state.t('markets_col_price_khr')),
                ),
                DataColumn(
                  numeric: true,
                  onSort: (_, __) => _toggleCryptoSort(_CryptoSortKey.change),
                  label: _tableHeader(c, state.t('markets_col_change_24h')),
                ),
                DataColumn(
                  numeric: true,
                  onSort: (_, __) => _toggleCryptoSort(_CryptoSortKey.marketCap),
                  label: _tableHeader(c, state.t('markets_col_market_cap')),
                ),
                DataColumn(
                  numeric: true,
                  onSort: (_, __) => _toggleCryptoSort(_CryptoSortKey.volume),
                  label: _tableHeader(c, state.t('markets_col_volume_24h')),
                ),
              ],
              rows: rows.map((coin) {
                final selected =
                    !compact && _selectedCryptoSymbol == coin.symbol;
                final pct = coin.change24hPct;
                final isPos = pct != null && pct > 0;
                final isNeg = pct != null && pct < 0;
                final pctColor = isPos
                    ? c.aiCyan
                    : isNeg
                        ? c.danger
                        : c.muted;

                return DataRow(
                  selected: selected,
                  color: WidgetStateProperty.resolveWith((states) {
                    if (selected) return c.accentSoft;
                    if (states.contains(WidgetState.hovered)) {
                      return c.field.withAlpha(110);
                    }
                    return null;
                  }),
                  onSelectChanged: (_) {
                    if (compact) {
                      setState(() {
                        _activeTab = _MarketTab.crypto;
                        _selectedCryptoSymbol = coin.symbol;
                      });
                    }
                    unawaited(_loadCryptoHistory(coin.symbol));
                  },
                  cells: [
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            coin.symbol,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                          ),
                          if ((coin.name ?? '').isNotEmpty)
                            Text(
                              coin.name!,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                        ],
                      ),
                    ),
                    DataCell(_monoText(c, formatUsd(coin.priceUsd), bold: true)),
                    DataCell(_monoText(c, formatKhr(coin.priceKhr), muted: true)),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isPos
                                ? Icons.arrow_drop_up_rounded
                                : isNeg
                                    ? Icons.arrow_drop_down_rounded
                                    : Icons.remove_rounded,
                            size: 16,
                            color: pctColor,
                          ),
                          Text(
                            formatSignedPercent(pct),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: pctColor,
                              fontFamily: AppTheme.monoFontFamily,
                              fontFamilyFallback:
                                  AppTheme.monoFontFamilyFallback,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(_monoText(c, formatCompactUsd(coin.marketCapUsd))),
                    DataCell(
                      _monoText(
                        c,
                        formatCompactUsd(coin.volume24hUsd),
                        muted: true,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFxSection(AppColors c, AppState state) {
    final rows = _filteredFx;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_fxLatest.isNotEmpty) ...[
          _FxQuickConverter(pairs: _fxLatest, state: state),
          const SizedBox(height: 16),
          MarketHistoryChart(
            title: _historyTitle.isNotEmpty
                ? _historyTitle
                : state.t('markets_history_title'),
            subtitle: _historySubtitle,
            points: _historyPoints,
            loading: _historyLoading,
            emptyText: state.t('markets_history_empty'),
            singlePointText: state.t('markets_history_single_point'),
            highLabel: state.t('markets_history_high'),
            lowLabel: state.t('markets_history_low'),
            latestLabel: state.t('markets_history_latest'),
            changeLabel: state.t('markets_history_change'),
            formatValue: _historyFormatter,
          ),
          const SizedBox(height: 16),
          _buildFilterField(c, state),
          const SizedBox(height: 12),
        ],
        if (_loading)
          const ShimmerBox(
            height: 200,
            borderRadius: BorderRadius.all(Radius.circular(14)),
          )
        else if (rows.isEmpty)
          _EmptyMarketCard(
            icon: Icons.currency_exchange_rounded,
            title: state.t('markets_fx_empty_title'),
            description: state.t('markets_fx_empty_desc'),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.line),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 40,
                dataRowMinHeight: 50,
                dataRowMaxHeight: 56,
                columnSpacing: 24,
                horizontalMargin: 16,
                dividerThickness: 0.6,
                showCheckboxColumn: false,
                columns: [
                  DataColumn(label: _tableHeader(c, state.t('markets_col_pair'))),
                  DataColumn(
                    numeric: true,
                    label: _tableHeader(c, state.t('markets_col_buy')),
                  ),
                  DataColumn(
                    numeric: true,
                    label: _tableHeader(c, state.t('markets_col_sell')),
                  ),
                  DataColumn(
                    numeric: true,
                    label: _tableHeader(c, state.t('markets_col_mid')),
                  ),
                  DataColumn(
                    label: _tableHeader(c, state.t('markets_col_source')),
                  ),
                ],
                rows: rows.map((pair) {
                  final selected = _selectedFx?.id == pair.id;
                  return DataRow(
                    selected: selected,
                    color: WidgetStateProperty.resolveWith((states) {
                      if (selected) return c.accentSoft;
                      return null;
                    }),
                    onSelectChanged: (_) => _loadFxHistory(pair),
                    cells: [
                      DataCell(
                        Text(
                          pair.pairLabel,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                      ),
                      DataCell(_monoText(c, formatRate(pair.buyRate))),
                      DataCell(_monoText(c, formatRate(pair.sellRate))),
                      DataCell(
                        _monoText(c, formatRate(pair.primaryRate), bold: true),
                      ),
                      DataCell(
                        Text(
                          formatSourceLabel(pair.sourceName),
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFilterField(AppColors c, AppState state) {
    return TextField(
      controller: _filterCtrl,
      onChanged: (v) => setState(() => _filterQuery = v),
      style: TextStyle(fontSize: 13.5, color: c.ink),
      decoration: InputDecoration(
        hintText: state.t('markets_filter_placeholder'),
        prefixIcon: Icon(Icons.search_rounded, size: 18, color: c.muted),
        suffixIcon: _filterQuery.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _filterCtrl.clear();
                  setState(() => _filterQuery = '');
                },
                icon: Icon(Icons.close_rounded, size: 17, color: c.muted),
              )
            : null,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      ),
    );
  }

  Widget _buildNewsSection(AppColors c, AppState state) {
    final articles = _activeNews;
    final langs = <(MarketNewsLang, String)>[
      (MarketNewsLang.all, state.t('markets_news_lang_all')),
      (MarketNewsLang.en, state.t('markets_news_lang_en')),
      (MarketNewsLang.km, state.t('markets_news_lang_km')),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                Text(
                  state.t('markets_news_heading'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: c.ink,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  state.t('markets_articles_count', {'count': articles.length}),
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ],
            ),
            if (_activeTab != _MarketTab.gold)
              Wrap(
                spacing: 6,
                children: langs.map((entry) {
                  final active = _newsLang == entry.$1;
                  return ChoiceChip(
                    label: Text(entry.$2),
                    selected: active,
                    onSelected: (_) => _reloadNewsForLang(entry.$1),
                    selectedColor: c.accentSoft,
                    backgroundColor: c.card,
                    side: BorderSide(color: active ? c.accent : c.line),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? c.accent : c.muted,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (_loading)
          const ShimmerBox(
            height: 180,
            borderRadius: BorderRadius.all(Radius.circular(14)),
          )
        else if (articles.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.line),
            ),
            child: Text(
              state.t('markets_news_empty'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: c.muted),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 700;
              if (!twoCols) {
                return Column(
                  children: articles
                      .map(
                        (a) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _MarketNewsCard(
                            article: a,
                            onTap: () => _openExternalUrl(a.url),
                          ),
                        ),
                      )
                      .toList(),
                );
              }
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: articles.map((a) {
                  final cardWidth = (constraints.maxWidth - 14) / 2;
                  return SizedBox(
                    width: cardWidth,
                    child: _MarketNewsCard(
                      article: a,
                      onTap: () => _openExternalUrl(a.url),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }

  Widget _tableHeader(AppColors c, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: c.muted,
      ),
    );
  }

  Widget _monoText(
    AppColors c,
    String text, {
    bool bold = false,
    bool muted = false,
  }) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: muted ? c.muted : c.ink,
        fontFamily: AppTheme.monoFontFamily,
        fontFamilyFallback: AppTheme.monoFontFamilyFallback,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _SnapshotCard extends StatelessWidget {
  const _SnapshotCard({
    required this.title,
    required this.meta,
    required this.headline,
    required this.subtext,
    required this.accentColor,
    required this.icon,
    required this.onTap,
    this.changePct,
  });

  final String title;
  final String meta;
  final String headline;
  final String subtext;
  final Color accentColor;
  final IconData icon;
  final VoidCallback onTap;
  final double? changePct;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasChange = changePct != null && changePct!.isFinite;
    final isPos = hasChange && changePct! > 0;
    final isNeg = hasChange && changePct! < 0;
    final changeColor = isPos
        ? c.aiCyan
        : isNeg
            ? c.danger
            : c.muted;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: accentColor),
                const SizedBox(width: 7),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    headline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: c.ink,
                      fontFamily: AppTheme.monoFontFamily,
                      fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (hasChange) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      formatSignedPercent(changePct),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: changeColor,
                        fontFamily: AppTheme.monoFontFamily,
                        fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtext,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyMarketCard extends StatelessWidget {
  const _EmptyMarketCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: c.muted),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.muted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _FxQuickConverter extends StatefulWidget {
  const _FxQuickConverter({required this.pairs, required this.state});

  final List<ExchangeRateItem> pairs;
  final AppState state;

  @override
  State<_FxQuickConverter> createState() => _FxQuickConverterState();
}

class _FxQuickConverterState extends State<_FxQuickConverter> {
  final TextEditingController _amountCtrl = TextEditingController(text: '100');
  int _selectedIdx = 0;
  bool _reversed = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (widget.pairs.isEmpty) return const SizedBox.shrink();
    final safeIdx = _selectedIdx.clamp(0, widget.pairs.length - 1);
    final pair = widget.pairs[safeIdx];
    final rate = getBestExchangeRate(pair);
    final amount = double.tryParse(_amountCtrl.text.trim().replaceAll(',', ''));

    double? converted;
    if (amount != null && amount.isFinite && rate != null && rate > 0) {
      converted = _reversed ? (amount / rate) : (amount * rate);
    }

    final fromCode = _reversed ? pair.targetCurrency : pair.baseCurrency;
    final toCode = _reversed ? pair.baseCurrency : pair.targetCurrency;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.state.t('markets_converter_title'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<int>(
                  value: safeIdx,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: List.generate(widget.pairs.length, (i) {
                    return DropdownMenuItem<int>(
                      value: i,
                      child: Text(
                        widget.pairs[i].pairLabel,
                        style: TextStyle(fontSize: 13, color: c.ink),
                      ),
                    );
                  }),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedIdx = val);
                  },
                ),
              ),
              SizedBox(
                width: 150,
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: c.ink,
                    fontFamily: AppTheme.monoFontFamily,
                    fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                  ),
                  decoration: InputDecoration(
                    labelText: '${widget.state.t('markets_converter_amount')} ($fromCode)',
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _reversed = !_reversed),
                icon: Icon(Icons.swap_horiz_rounded, color: c.accent),
                tooltip: 'Swap',
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.state.t('markets_converter_result'),
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    converted != null
                        ? formatCurrencyAmount(converted, toCode)
                        : '—',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: c.ink,
                      fontFamily: AppTheme.monoFontFamily,
                      fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MarketNewsCard extends StatelessWidget {
  const _MarketNewsCard({required this.article, required this.onTap});

  final MarketNewsArticle article;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kindLabel = article.marketKind == MarketKind.gold
        ? 'Gold'
        : article.marketKind == MarketKind.crypto
            ? 'Crypto'
            : 'FX';
    final timestamp =
        formatMarketTimestamp(article.publishedAt ?? article.scrapedAt);
    final metaParts = <String>[
      kindLabel,
      if ((article.source ?? '').isNotEmpty) formatSourceLabel(article.source),
      if (timestamp.isNotEmpty) timestamp,
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: article.url != null ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ArticleImage(
              imageUrl: article.imageUrl,
              width: 88,
              height: 76,
              borderRadius: BorderRadius.circular(10),
              memCacheWidth: 220,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: c.muted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    article.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                      height: 1.35,
                    ),
                  ),
                  if ((article.summary ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      article.summary!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.muted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (article.url != null)
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 2),
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 14,
                  color: c.muted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
