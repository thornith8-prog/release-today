import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  ArrowDownRight,
  ArrowLeftRight,
  ArrowUpDown,
  ArrowUpRight,
  ExternalLink,
  Minus,
  RefreshCw,
  Search,
  X,
} from 'lucide-react';
import { useSearchParams } from 'react-router-dom';
import { ArticleImage } from '../components/ArticleImage';
import { MarketHistoryChart } from '../components/MarketHistoryChart';
import { useApp } from '../context/AppContext';
import { MarketsRepository } from '../services/repositories';
import {
  type CryptoPriceItem,
  type ExchangeRateItem,
  type GoldMarketScope,
  type GoldPriceItem,
  type MarketKind,
  type MarketNewsArticle,
  type MarketNewsLang,
  toSafeHttpUrl,
} from '../types/models';
import {
  buildCryptoHistorySeries,
  buildExchangeRateHistorySeries,
  buildGoldHistorySeries,
  formatCompactUsd,
  formatCurrencyAmount,
  formatKhr,
  formatMarketDateShort,
  formatMarketTimestamp,
  formatRate,
  formatSignedPercent,
  formatSourceLabel,
  formatUsd,
  getBestExchangeRate,
  getLatestTimestamp,
  mergeMarketNews,
  sortCryptoByMarketCap,
} from '../utils/marketUtils';

type MarketsTab = 'overview' | 'gold' | 'crypto' | 'fx';
type CryptoSortKey = 'marketCapUsd' | 'priceUsd' | 'change24hPct' | 'volume24hUsd';
type NewsFilter = 'all' | MarketKind;

const TAB_PARAM_MAP: Record<string, MarketsTab> = {
  overview: 'overview',
  gold: 'gold',
  crypto: 'crypto',
  fx: 'fx',
  'exchange-rates': 'fx',
};

const TIMEFRAME_OPTIONS = [
  { hours: 24, label: '24h' },
  { hours: 72, label: '72h' },
  { hours: 168, label: '7d' },
  { hours: 720, label: '30d' },
] as const;

function parseTabParam(raw: string | null): MarketsTab {
  if (!raw) return 'overview';
  return TAB_PARAM_MAP[raw.trim().toLowerCase()] ?? 'overview';
}

function ChangeIndicator({ value }: { value: number | null }) {
  if (value === null || !Number.isFinite(value)) {
    return <span className="font-mono text-xs tabular-nums text-[var(--color-muted)]">—</span>;
  }
  if (value > 0) {
    return (
      <span
        className="inline-flex items-center justify-end gap-0.5 font-mono text-xs font-semibold tabular-nums"
        style={{ color: '#16A34A' }}
      >
        <ArrowUpRight className="h-3.5 w-3.5 shrink-0" />
        <span>{formatSignedPercent(value)}</span>
      </span>
    );
  }
  if (value < 0) {
    return (
      <span
        className="inline-flex items-center justify-end gap-0.5 font-mono text-xs font-semibold tabular-nums"
        style={{ color: 'var(--color-danger)' }}
      >
        <ArrowDownRight className="h-3.5 w-3.5 shrink-0" />
        <span>{formatSignedPercent(value)}</span>
      </span>
    );
  }
  return (
    <span className="inline-flex items-center justify-end gap-0.5 font-mono text-xs font-medium tabular-nums text-[var(--color-muted)]">
      <Minus className="h-3.5 w-3.5 shrink-0" />
      <span>0.00%</span>
    </span>
  );
}

function TableSkeleton({ rows = 5 }: { rows?: number }) {
  return (
    <div className="space-y-2 p-4">
      {Array.from({ length: rows }).map((_, i) => (
        <div key={i} className="h-10 w-full rounded-lg shimmer-bg" />
      ))}
    </div>
  );
}

function NewsSkeleton({ count = 4 }: { count?: number }) {
  return (
    <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
      {Array.from({ length: count }).map((_, i) => (
        <div
          key={i}
          className="flex gap-3.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-3.5"
        >
          <div className="h-20 w-24 shrink-0 rounded-lg shimmer-bg" />
          <div className="flex-1 space-y-2 py-1">
            <div className="h-3 w-28 rounded shimmer-bg" />
            <div className="h-4 w-full rounded shimmer-bg" />
            <div className="h-3 w-4/5 rounded shimmer-bg" />
          </div>
        </div>
      ))}
    </div>
  );
}

function MarketNewsList({
  articles,
  loading,
  error,
  emptyText,
  onRetry,
  retryLabel,
  locale,
  kindLabel,
}: {
  articles: MarketNewsArticle[];
  loading: boolean;
  error: string | null;
  emptyText: string;
  onRetry: () => void;
  retryLabel: string;
  locale: 'en' | 'km';
  kindLabel: (kind: MarketKind) => string;
}) {
  if (loading && articles.length === 0) {
    return <NewsSkeleton />;
  }
  if (error && articles.length === 0) {
    return (
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-5">
        <p className="text-sm text-[var(--color-danger)]">{error}</p>
        <button
          type="button"
          onClick={onRetry}
          className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--color-line)] px-3.5 py-2 text-xs font-semibold text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer whitespace-nowrap shrink-0"
        >
          <RefreshCw className="h-3.5 w-3.5" />
          <span>{retryLabel}</span>
        </button>
      </div>
    );
  }
  if (articles.length === 0) {
    return (
      <div className="rounded-xl border border-dashed border-[var(--color-line)] bg-[var(--color-card)] px-5 py-10 text-center text-sm text-[var(--color-muted)]">
        {emptyText}
      </div>
    );
  }

  return (
    <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
      {articles.map((article, idx) => {
        const safeUrl = toSafeHttpUrl(article.url);
        const dateLabel = formatMarketDateShort(article.publishedAt ?? article.scrapedAt, locale);
        const sourceLabel = formatSourceLabel(article.source);
        const body = (
          <>
            <div className="relative h-20 w-24 shrink-0 overflow-hidden rounded-lg bg-[var(--color-field)] sm:h-24 sm:w-28">
              <ArticleImage
                src={article.imageUrl}
                alt={article.title || 'Market news'}
                className="h-full w-full object-cover transition-transform duration-200 group-hover:scale-[1.03]"
              />
            </div>
            <div className="flex min-w-0 flex-1 flex-col">
              <div className="flex flex-wrap items-center gap-x-1.5 gap-y-0.5 text-[11px] text-[var(--color-muted)]">
                <span className="font-medium text-[var(--color-badge)]">
                  {kindLabel(article.marketKind)}
                </span>
                {sourceLabel && (
                  <>
                    <span aria-hidden="true">·</span>
                    <span className="truncate">{sourceLabel}</span>
                  </>
                )}
                {dateLabel && (
                  <>
                    <span aria-hidden="true">·</span>
                    <span className="tabular-nums whitespace-nowrap">{dateLabel}</span>
                  </>
                )}
              </div>
              <h3 className="mt-1 line-clamp-2 text-sm font-semibold leading-snug text-[var(--color-ink)] group-hover:text-[var(--color-accent)]">
                {article.title}
              </h3>
              {article.summary && (
                <p className="mt-1 line-clamp-2 text-xs leading-relaxed text-[var(--color-muted)]">
                  {article.summary}
                </p>
              )}
              {safeUrl && (
                <div className="mt-auto pt-1.5 inline-flex items-center gap-1 text-[11px] font-medium text-[var(--color-muted)] group-hover:text-[var(--color-ink)]">
                  <ExternalLink className="h-3 w-3 shrink-0" />
                  <span className="truncate">
                    {(() => {
                      try {
                        return new URL(safeUrl).hostname.replace(/^www\./i, '');
                      } catch {
                        return sourceLabel;
                      }
                    })()}
                  </span>
                </div>
              )}
            </div>
          </>
        );

        const cardKey = `${article.marketKind}-${article.id ?? article.url ?? idx}`;
        if (safeUrl) {
          return (
            <a
              key={cardKey}
              href={safeUrl}
              target="_blank"
              rel="noopener noreferrer"
              className="group flex gap-3.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-3.5 transition-colors hover:border-[var(--color-accent)]/40 hover:bg-[var(--color-field)]/40 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--color-accent)]"
            >
              {body}
            </a>
          );
        }
        return (
          <div
            key={cardKey}
            className="flex gap-3.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-3.5"
          >
            {body}
          </div>
        );
      })}
    </div>
  );
}

function FxQuickConverter({
  rates,
  title,
  amountLabel,
  resultLabel,
}: {
  rates: ExchangeRateItem[];
  title: string;
  amountLabel: string;
  resultLabel: string;
}) {
  const [selectedPairIndex, setSelectedPairIndex] = useState(0);
  const [amountRaw, setAmountRaw] = useState('100');
  const [reversed, setReversed] = useState(false);

  const usableRates = useMemo(
    () => rates.filter((r) => getBestExchangeRate(r) !== null && (getBestExchangeRate(r) ?? 0) > 0),
    [rates],
  );

  if (usableRates.length === 0) return null;

  const safeIdx = selectedPairIndex < usableRates.length ? selectedPairIndex : 0;
  const active = usableRates[safeIdx];
  const rate = getBestExchangeRate(active) ?? 0;
  const amount = Number(amountRaw.replace(/,/g, ''));
  const validAmount = Number.isFinite(amount) && amount >= 0 ? amount : 0;

  const fromCurrency = reversed ? active.targetCurrency : active.baseCurrency;
  const toCurrency = reversed ? active.baseCurrency : active.targetCurrency;
  const converted = reversed ? (rate > 0 ? validAmount / rate : 0) : validAmount * rate;

  return (
    <div className="rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-5">
      <h3 className="text-sm font-semibold text-[var(--color-ink)]">{title}</h3>
      <div className="mt-3 grid grid-cols-1 gap-3 sm:grid-cols-[1fr_auto_1fr_1.2fr] sm:items-end">
        <div>
          <label
            htmlFor="fx-converter-amount"
            className="mb-1 block text-[11px] font-medium text-[var(--color-muted)]"
          >
            {amountLabel} ({fromCurrency})
          </label>
          <input
            id="fx-converter-amount"
            type="number"
            min="0"
            step="any"
            value={amountRaw}
            onChange={(e) => setAmountRaw(e.target.value)}
            className="w-full rounded-lg border border-[var(--color-line)] bg-[var(--color-field)] px-3 py-2 font-mono text-sm tabular-nums text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none"
          />
        </div>

        <button
          type="button"
          onClick={() => setReversed((r) => !r)}
          aria-label="Swap currencies"
          className="inline-flex h-10 w-10 items-center justify-center rounded-lg border border-[var(--color-line)] bg-[var(--color-field)] text-[var(--color-ink)] transition-colors hover:bg-[var(--color-line)]/50 cursor-pointer"
        >
          <ArrowLeftRight className="h-4 w-4" />
        </button>

        <div>
          <label
            htmlFor="fx-converter-pair"
            className="mb-1 block text-[11px] font-medium text-[var(--color-muted)]"
          >
            Pair
          </label>
          <select
            id="fx-converter-pair"
            value={safeIdx}
            onChange={(e) => {
              setSelectedPairIndex(Number(e.target.value));
              setReversed(false);
            }}
            className="w-full rounded-lg border border-[var(--color-line)] bg-[var(--color-field)] px-3 py-2 font-mono text-sm text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none"
          >
            {usableRates.map((r, idx) => (
              <option key={`${r.id}-${r.baseCurrency}-${r.targetCurrency}`} value={idx}>
                {r.baseCurrency} / {r.targetCurrency}
              </option>
            ))}
          </select>
        </div>

        <div className="rounded-lg border border-[var(--color-line)] bg-[var(--color-field)]/60 px-3.5 py-2">
          <div className="text-[11px] text-[var(--color-muted)]">
            {resultLabel} ({toCurrency})
          </div>
          <div className="mt-0.5 truncate font-mono text-base font-semibold tabular-nums text-[var(--color-ink)]">
            {formatCurrencyAmount(converted, toCurrency)}
          </div>
        </div>
      </div>
    </div>
  );
}

export function MarketsPage() {
  const { language, onlineRecoveryCount, t } = useApp();
  const [searchParams, setSearchParams] = useSearchParams();
  const activeTab = parseTabParam(searchParams.get('tab'));

  const [hours, setHours] = useState<number>(72);
  const [goldMarketFilter, setGoldMarketFilter] = useState<'all' | GoldMarketScope>('all');
  const [newsFilter, setNewsFilter] = useState<NewsFilter>('all');
  const [newsLang, setNewsLang] = useState<MarketNewsLang>('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [cryptoSort, setCryptoSort] = useState<{ key: CryptoSortKey; dir: 'asc' | 'desc' }>({
    key: 'marketCapUsd',
    dir: 'desc',
  });

  // Live data states
  const [goldPrices, setGoldPrices] = useState<GoldPriceItem[]>([]);
  const [cryptoPrices, setCryptoPrices] = useState<CryptoPriceItem[]>([]);
  const [fxRates, setFxRates] = useState<ExchangeRateItem[]>([]);
  const [goldNews, setGoldNews] = useState<MarketNewsArticle[]>([]);
  const [cryptoNews, setCryptoNews] = useState<MarketNewsArticle[]>([]);
  const [fxNews, setFxNews] = useState<MarketNewsArticle[]>([]);

  const [loadingLatest, setLoadingLatest] = useState(true);
  const [loadingNews, setLoadingNews] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [newsError, setNewsError] = useState<string | null>(null);

  // History panel selections
  const [selectedCryptoSymbol, setSelectedCryptoSymbol] = useState<string>('BTC');
  const [cryptoHistory, setCryptoHistory] = useState<CryptoPriceItem[]>([]);
  const [cryptoHistoryLoading, setCryptoHistoryLoading] = useState(false);

  const [goldHistory, setGoldHistory] = useState<GoldPriceItem[]>([]);
  const [goldHistoryLoading, setGoldHistoryLoading] = useState(false);

  const [selectedFxPair, setSelectedFxPair] = useState<{ base: string; target: string } | null>(
    null,
  );
  const [fxHistory, setFxHistory] = useState<ExchangeRateItem[]>([]);
  const [fxHistoryLoading, setFxHistoryLoading] = useState(false);

  const reqSeqRef = useRef(0);

  const setTab = (next: MarketsTab) => {
    const params = new URLSearchParams(searchParams);
    if (next === 'overview') {
      params.delete('tab');
    } else {
      params.set('tab', next);
    }
    setSearchParams(params, { replace: true });
  };

  const fetchPrices = useCallback(
    async (isManual = false) => {
      const seq = ++reqSeqRef.current;
      if (isManual) setRefreshing(true);
      else setLoadingLatest(true);
      setLoadError(null);

      const [goldRes, cryptoRes, fxRes] = await Promise.allSettled([
        MarketsRepository.goldLatest(
          goldMarketFilter === 'all' ? undefined : { market: goldMarketFilter },
        ),
        MarketsRepository.cryptoLatest(),
        MarketsRepository.exchangeRatesLatest(),
      ]);

      if (seq !== reqSeqRef.current) return;

      let failures = 0;
      if (goldRes.status === 'fulfilled') {
        setGoldPrices(goldRes.value);
      } else {
        failures += 1;
      }
      if (cryptoRes.status === 'fulfilled') {
        const sorted = sortCryptoByMarketCap(cryptoRes.value);
        setCryptoPrices(sorted);
        setSelectedCryptoSymbol((prev) => {
          if (sorted.some((c) => c.symbol === prev)) return prev;
          return sorted[0]?.symbol ?? 'BTC';
        });
      } else {
        failures += 1;
      }
      if (fxRes.status === 'fulfilled') {
        setFxRates(fxRes.value);
        setSelectedFxPair((prev) => {
          if (
            prev &&
            fxRes.value.some(
              (r) => r.baseCurrency === prev.base && r.targetCurrency === prev.target,
            )
          ) {
            return prev;
          }
          const usdKhr = fxRes.value.find(
            (r) => r.baseCurrency === 'USD' && r.targetCurrency === 'KHR',
          );
          const first = usdKhr ?? fxRes.value[0];
          return first
            ? { base: first.baseCurrency, target: first.targetCurrency }
            : null;
        });
      } else {
        failures += 1;
      }

      if (failures === 3) {
        setLoadError(t('markets_load_failed'));
      }
      setLoadingLatest(false);
      setRefreshing(false);
    },
    [goldMarketFilter, t],
  );

  const fetchNews = useCallback(async () => {
    setLoadingNews(true);
    setNewsError(null);
    const [gNews, cNews, fNews] = await Promise.allSettled([
      MarketsRepository.goldNews({ hours, limit: 20 }),
      MarketsRepository.cryptoNews({ lang: newsLang, hours, limit: 20 }),
      MarketsRepository.exchangeRatesNews({ lang: newsLang, hours, limit: 20 }),
    ]);

    let failures = 0;
    if (gNews.status === 'fulfilled') setGoldNews(gNews.value);
    else failures += 1;
    if (cNews.status === 'fulfilled') setCryptoNews(cNews.value);
    else failures += 1;
    if (fNews.status === 'fulfilled') setFxNews(fNews.value);
    else failures += 1;

    if (failures === 3) {
      setNewsError(t('markets_load_failed'));
    }
    setLoadingNews(false);
  }, [hours, newsLang, t]);

  useEffect(() => {
    void fetchPrices(false);
  }, [fetchPrices]);

  useEffect(() => {
    void fetchNews();
  }, [fetchNews]);

  // Recover automatically after coming back online
  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    void fetchPrices(true);
    void fetchNews();
  }, [fetchNews, fetchPrices, onlineRecoveryCount]);

  // Load selected crypto history
  useEffect(() => {
    if (!selectedCryptoSymbol) return;
    let cancelled = false;
    setCryptoHistoryLoading(true);
    void MarketsRepository.cryptoHistory({
      symbol: selectedCryptoSymbol,
      hours,
      limit: 200,
    })
      .then((items) => {
        if (!cancelled) setCryptoHistory(items);
      })
      .catch(() => {
        if (!cancelled) setCryptoHistory([]);
      })
      .finally(() => {
        if (!cancelled) setCryptoHistoryLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [hours, selectedCryptoSymbol]);

  // Load gold history when viewing Gold tab
  useEffect(() => {
    if (activeTab !== 'gold') return;
    let cancelled = false;
    setGoldHistoryLoading(true);
    void MarketsRepository.goldHistory({
      market: goldMarketFilter === 'all' ? undefined : goldMarketFilter,
      hours,
      limit: 200,
    })
      .then((items) => {
        if (!cancelled) setGoldHistory(items);
      })
      .catch(() => {
        if (!cancelled) setGoldHistory([]);
      })
      .finally(() => {
        if (!cancelled) setGoldHistoryLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [activeTab, goldMarketFilter, hours]);

  // Load selected FX pair history when viewing Exchange Rates tab
  useEffect(() => {
    if (activeTab !== 'fx' || !selectedFxPair) return;
    let cancelled = false;
    setFxHistoryLoading(true);
    void MarketsRepository.exchangeRatesHistory({
      baseCurrency: selectedFxPair.base,
      targetCurrency: selectedFxPair.target,
      hours,
      limit: 200,
    })
      .then((items) => {
        if (!cancelled) setFxHistory(items);
      })
      .catch(() => {
        if (!cancelled) setFxHistory([]);
      })
      .finally(() => {
        if (!cancelled) setFxHistoryLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [activeTab, hours, selectedFxPair]);

  const handleRefreshAll = () => {
    void fetchPrices(true);
    void fetchNews();
  };

  const toggleCryptoSort = (key: CryptoSortKey) => {
    setCryptoSort((prev) =>
      prev.key === key
        ? { key, dir: prev.dir === 'desc' ? 'asc' : 'desc' }
        : { key, dir: 'desc' },
    );
  };

  const filteredCrypto = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    const base = q
      ? cryptoPrices.filter(
          (c) =>
            c.symbol.toLowerCase().includes(q) ||
            c.name.toLowerCase().includes(q) ||
            c.sourceName.toLowerCase().includes(q),
        )
      : cryptoPrices;
    return [...base].sort((a, b) => {
      const av = a[cryptoSort.key] ?? (cryptoSort.dir === 'desc' ? -Infinity : Infinity);
      const bv = b[cryptoSort.key] ?? (cryptoSort.dir === 'desc' ? -Infinity : Infinity);
      if (av === bv) return a.symbol.localeCompare(b.symbol);
      return cryptoSort.dir === 'desc' ? bv - av : av - bv;
    });
  }, [cryptoPrices, cryptoSort, searchQuery]);

  const filteredFx = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return fxRates;
    return fxRates.filter(
      (r) =>
        `${r.baseCurrency}/${r.targetCurrency}`.toLowerCase().includes(q) ||
        `${r.baseCurrency}${r.targetCurrency}`.toLowerCase().includes(q) ||
        r.sourceName.toLowerCase().includes(q),
    );
  }, [fxRates, searchQuery]);

  const latestUpdated = useMemo(() => {
    const allTs = [
      ...goldPrices.map((g) => g.quotedAt ?? g.scrapedAt),
      ...cryptoPrices.map((c) => c.quotedAt ?? c.scrapedAt),
      ...fxRates.map((r) => r.quotedAt ?? r.scrapedAt),
    ];
    return getLatestTimestamp(allTs);
  }, [cryptoPrices, fxRates, goldPrices]);

  const btcQuote = useMemo(
    () => cryptoPrices.find((c) => c.symbol === 'BTC') ?? cryptoPrices[0] ?? null,
    [cryptoPrices],
  );
  const topGold = goldPrices[0] ?? null;
  const primaryFx = useMemo(
    () =>
      fxRates.find((r) => r.baseCurrency === 'USD' && r.targetCurrency === 'KHR') ??
      fxRates[0] ??
      null,
    [fxRates],
  );

  const selectedCryptoItem = useMemo(
    () => cryptoPrices.find((c) => c.symbol === selectedCryptoSymbol) ?? null,
    [cryptoPrices, selectedCryptoSymbol],
  );

  const kindLabel = useCallback(
    (kind: MarketKind) => {
      if (kind === 'gold') return t('markets_tab_gold');
      if (kind === 'crypto') return t('markets_tab_crypto');
      return t('markets_tab_fx');
    },
    [t],
  );

  const overviewNews = useMemo(() => {
    if (newsFilter === 'gold') return goldNews;
    if (newsFilter === 'crypto') return cryptoNews;
    if (newsFilter === 'exchange-rates') return fxNews;
    return mergeMarketNews([goldNews, cryptoNews, fxNews]);
  }, [cryptoNews, fxNews, goldNews, newsFilter]);

  const cryptoChartPoints = useMemo(
    () => buildCryptoHistorySeries(cryptoHistory),
    [cryptoHistory],
  );
  const goldChartPoints = useMemo(
    () => buildGoldHistorySeries(goldHistory),
    [goldHistory],
  );
  const fxChartPoints = useMemo(
    () => buildExchangeRateHistorySeries(fxHistory),
    [fxHistory],
  );

  const showSearchInput = activeTab === 'crypto' || activeTab === 'fx';

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto w-full max-w-[1160px] px-4 py-5 sm:px-6 lg:px-10 pb-12">
        {/* Header */}
        <header className="flex flex-wrap items-end justify-between gap-4 border-b border-[var(--color-line)] pb-5">
          <div className="min-w-0">
            <h1 className="text-2xl font-bold tracking-tight text-[var(--color-ink)] sm:text-[28px] [text-wrap:balance]">
              {t('markets_title')}
            </h1>
            <p className="mt-1 max-w-2xl text-sm text-[var(--color-muted)]">
              {t('markets_subtitle')}
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-3 shrink-0">
            {latestUpdated && (
              <span className="text-xs tabular-nums text-[var(--color-muted)] whitespace-nowrap">
                {t('markets_updated', {
                  time: formatMarketTimestamp(latestUpdated, language),
                })}
              </span>
            )}
            <button
              type="button"
              onClick={handleRefreshAll}
              disabled={refreshing}
              className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-card)] px-3.5 text-xs font-semibold text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-55 whitespace-nowrap shrink-0"
            >
              <RefreshCw className={`h-3.5 w-3.5 ${refreshing ? 'animate-spin' : ''}`} />
              <span>{refreshing ? t('markets_refreshing') : t('markets_refresh')}</span>
            </button>
          </div>
        </header>

        {/* Controls Bar: Segmented Tabs + Timeframe + Search */}
        <div className="mt-5 flex flex-wrap items-center justify-between gap-3">
          <div
            role="tablist"
            aria-label={t('markets')}
            className="inline-flex items-center gap-1 overflow-x-auto rounded-lg bg-[var(--color-field)] p-1"
          >
            {(
              [
                { id: 'overview', label: t('markets_tab_overview') },
                { id: 'gold', label: t('markets_tab_gold') },
                { id: 'crypto', label: t('markets_tab_crypto') },
                { id: 'fx', label: t('markets_tab_fx') },
              ] as const
            ).map((tab) => {
              const selected = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  role="tab"
                  aria-selected={selected}
                  onClick={() => setTab(tab.id)}
                  className={`rounded-md px-3.5 py-1.5 text-xs font-semibold transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                    selected
                      ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-sm'
                      : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                  }`}
                >
                  {tab.label}
                </button>
              );
            })}
          </div>

          <div className="flex flex-wrap items-center gap-2">
            {showSearchInput && (
              <div className="relative">
                <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder={t('markets_filter_placeholder')}
                  className="h-9 w-56 rounded-lg border border-[var(--color-line)] bg-[var(--color-card)] pl-8 pr-7 text-xs text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none sm:w-64"
                />
                {searchQuery && (
                  <button
                    type="button"
                    aria-label={t('close')}
                    onClick={() => setSearchQuery('')}
                    className="absolute right-2 top-1/2 -translate-y-1/2 text-[var(--color-muted)] hover:text-[var(--color-ink)] cursor-pointer"
                  >
                    <X className="h-3.5 w-3.5" />
                  </button>
                )}
              </div>
            )}

            <div className="inline-flex items-center gap-0.5 rounded-lg bg-[var(--color-field)] p-1">
              {TIMEFRAME_OPTIONS.map((opt) => (
                <button
                  key={opt.hours}
                  type="button"
                  onClick={() => setHours(opt.hours)}
                  className={`rounded-md px-2.5 py-1 text-xs font-medium tabular-nums transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                    hours === opt.hours
                      ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-sm'
                      : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                  }`}
                >
                  {opt.label}
                </button>
              ))}
            </div>
          </div>
        </div>

        {loadError && (
          <div className="mt-4 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-[var(--color-danger)]/35 bg-[var(--color-danger)]/5 px-4 py-3 text-sm text-[var(--color-danger)]">
            <span>{loadError}</span>
            <button
              type="button"
              onClick={handleRefreshAll}
              className="rounded-lg border border-[var(--color-danger)]/40 px-3 py-1 text-xs font-semibold hover:bg-[var(--color-danger)]/10 cursor-pointer whitespace-nowrap"
            >
              {t('retry')}
            </button>
          </div>
        )}

        {/* OVERVIEW TAB */}
        {activeTab === 'overview' && (
          <div className="mt-6 space-y-8">
            {/* 3-Column Market Snapshot Strip */}
            <section className="grid grid-cols-1 gap-4 md:grid-cols-3">
              <button
                type="button"
                onClick={() => setTab('gold')}
                className="group flex flex-col justify-between rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 text-left transition-colors hover:border-[var(--color-accent)]/45 cursor-pointer"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-medium text-[var(--color-muted)]">
                    {t('markets_tab_gold')}
                  </span>
                  <span className="text-xs text-[var(--color-muted)] tabular-nums">
                    {goldPrices.length > 0
                      ? t('markets_quotes_count', { count: goldPrices.length })
                      : t('markets_articles_count', { count: goldNews.length })}
                  </span>
                </div>
                <div className="mt-3">
                  {loadingLatest && !topGold ? (
                    <div className="h-7 w-32 rounded shimmer-bg" />
                  ) : topGold ? (
                    <>
                      <div className="font-mono text-2xl font-bold tabular-nums text-[var(--color-ink)]">
                        {formatCurrencyAmount(
                          topGold.spotPrice ?? topGold.sellPrice ?? topGold.buyPrice,
                          topGold.currency,
                        )}
                      </div>
                      <div className="mt-1 text-xs text-[var(--color-muted)]">
                        {[topGold.market, topGold.purity, topGold.unit].filter(Boolean).join(' · ')}
                      </div>
                    </>
                  ) : (
                    <>
                      <div className="text-sm font-semibold text-[var(--color-ink)]">
                        {t('markets_gold_empty_title')}
                      </div>
                      <div className="mt-1 text-xs text-[var(--color-muted)]">
                        {goldNews.length > 0
                          ? t('markets_articles_count', { count: goldNews.length })
                          : t('markets_history_empty')}
                      </div>
                    </>
                  )}
                </div>
              </button>

              <button
                type="button"
                onClick={() => setTab('crypto')}
                className="group flex flex-col justify-between rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 text-left transition-colors hover:border-[var(--color-accent)]/45 cursor-pointer"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-medium text-[var(--color-muted)]">
                    {t('markets_tab_crypto')}
                  </span>
                  <span className="text-xs text-[var(--color-muted)] tabular-nums">
                    {t('markets_assets_count', { count: cryptoPrices.length })}
                  </span>
                </div>
                <div className="mt-3">
                  {loadingLatest && !btcQuote ? (
                    <div className="h-7 w-36 rounded shimmer-bg" />
                  ) : btcQuote ? (
                    <>
                      <div className="flex items-baseline justify-between gap-2">
                        <span className="font-mono text-2xl font-bold tabular-nums text-[var(--color-ink)]">
                          {formatUsd(btcQuote.priceUsd)}
                        </span>
                        <ChangeIndicator value={btcQuote.change24hPct} />
                      </div>
                      <div className="mt-1 text-xs text-[var(--color-muted)]">
                        {btcQuote.name} · {btcQuote.symbol} · {formatKhr(btcQuote.priceKhr)}
                      </div>
                    </>
                  ) : (
                    <div className="text-sm font-semibold text-[var(--color-ink)]">
                      {t('markets_crypto_empty_title')}
                    </div>
                  )}
                </div>
              </button>

              <button
                type="button"
                onClick={() => setTab('fx')}
                className="group flex flex-col justify-between rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 text-left transition-colors hover:border-[var(--color-accent)]/45 cursor-pointer"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-medium text-[var(--color-muted)]">
                    {t('markets_tab_fx')}
                  </span>
                  <span className="text-xs text-[var(--color-muted)] tabular-nums">
                    {fxRates.length > 0
                      ? t('markets_pairs_count', { count: fxRates.length })
                      : t('markets_articles_count', { count: fxNews.length })}
                  </span>
                </div>
                <div className="mt-3">
                  {loadingLatest && !primaryFx ? (
                    <div className="h-7 w-32 rounded shimmer-bg" />
                  ) : primaryFx ? (
                    <>
                      <div className="font-mono text-2xl font-bold tabular-nums text-[var(--color-ink)]">
                        {formatRate(getBestExchangeRate(primaryFx))}
                      </div>
                      <div className="mt-1 text-xs text-[var(--color-muted)]">
                        {primaryFx.baseCurrency} / {primaryFx.targetCurrency}
                        {primaryFx.sourceName ? ` · ${formatSourceLabel(primaryFx.sourceName)}` : ''}
                      </div>
                    </>
                  ) : (
                    <>
                      <div className="text-sm font-semibold text-[var(--color-ink)]">
                        {t('markets_fx_empty_title')}
                      </div>
                      <div className="mt-1 text-xs text-[var(--color-muted)]">
                        {fxNews.length > 0
                          ? t('markets_articles_count', { count: fxNews.length })
                          : t('markets_history_empty')}
                      </div>
                    </>
                  )}
                </div>
              </button>
            </section>

            {/* Live Crypto Prices Table + Inline History */}
            <section className="space-y-4">
              <div className="flex flex-wrap items-baseline justify-between gap-2">
                <div>
                  <h2 className="text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                    {t('markets_tab_crypto')}
                  </h2>
                  <p className="text-xs text-[var(--color-muted)]">
                    {t('markets_select_asset')}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setTab('crypto')}
                  className="text-xs font-semibold text-[var(--color-badge)] hover:underline cursor-pointer whitespace-nowrap"
                >
                  {t('markets_tab_crypto')} →
                </button>
              </div>

              <div className="overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-card)]">
                {loadingLatest && cryptoPrices.length === 0 ? (
                  <TableSkeleton rows={6} />
                ) : cryptoPrices.length === 0 ? (
                  <div className="px-5 py-8 text-center text-sm text-[var(--color-muted)]">
                    {t('markets_crypto_empty_desc')}
                  </div>
                ) : (
                  <div className="overflow-x-auto">
                    <table className="w-full min-w-[680px] border-collapse text-sm">
                      <thead>
                        <tr className="border-b border-[var(--color-line)] text-xs font-medium text-[var(--color-muted)]">
                          <th className="px-4 py-2.5 text-left">{t('markets_col_asset')}</th>
                          <th className="px-4 py-2.5 text-right">{t('markets_col_price_usd')}</th>
                          <th className="px-4 py-2.5 text-right">{t('markets_col_price_khr')}</th>
                          <th className="px-4 py-2.5 text-right">{t('markets_col_change_24h')}</th>
                          <th className="px-4 py-2.5 text-right">{t('markets_col_market_cap')}</th>
                          <th className="px-4 py-2.5 text-right">{t('markets_col_volume_24h')}</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-[var(--color-line)]/70">
                        {cryptoPrices.map((coin) => {
                          const isSelected = coin.symbol === selectedCryptoSymbol;
                          return (
                            <tr
                              key={`${coin.sourceName}-${coin.symbol}`}
                              onClick={() => setSelectedCryptoSymbol(coin.symbol)}
                              className={`cursor-pointer transition-colors ${
                                isSelected
                                  ? 'bg-[var(--color-accent-soft)]/60'
                                  : 'hover:bg-[var(--color-field)]/55'
                              }`}
                            >
                              <td className="px-4 py-2.5">
                                <div className="flex items-baseline gap-2">
                                  <span className="font-semibold text-[var(--color-ink)]">
                                    {coin.name}
                                  </span>
                                  <span className="font-mono text-xs text-[var(--color-muted)]">
                                    {coin.symbol}
                                  </span>
                                </div>
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono font-semibold tabular-nums text-[var(--color-ink)]">
                                {formatUsd(coin.priceUsd)}
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono text-xs tabular-nums text-[var(--color-muted)]">
                                {formatKhr(coin.priceKhr)}
                              </td>
                              <td className="px-4 py-2.5 text-right">
                                <ChangeIndicator value={coin.change24hPct} />
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono text-xs tabular-nums text-[var(--color-ink)]">
                                {formatCompactUsd(coin.marketCapUsd)}
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono text-xs tabular-nums text-[var(--color-muted)]">
                                {formatCompactUsd(coin.volume24hUsd)}
                              </td>
                            </tr>
                          );
                        })}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>

              {selectedCryptoItem && (
                <MarketHistoryChart
                  title={`${selectedCryptoItem.name} (${selectedCryptoItem.symbol}) · ${t('markets_history_title')}`}
                  subtitle={[
                    formatSourceLabel(selectedCryptoItem.sourceName),
                    formatMarketTimestamp(
                      selectedCryptoItem.quotedAt ?? selectedCryptoItem.scrapedAt,
                      language,
                    ),
                  ]
                    .filter(Boolean)
                    .join(' · ')}
                  points={cryptoChartPoints}
                  loading={cryptoHistoryLoading}
                  emptyText={t('markets_history_empty')}
                  singlePointText={t('markets_history_single_point')}
                  highLabel={t('markets_history_high')}
                  lowLabel={t('markets_history_low')}
                  latestLabel={t('markets_history_latest')}
                  changeLabel={t('markets_history_change')}
                  formatValue={formatUsd}
                />
              )}
            </section>

            {/* Gold & Exchange Rates Split Section */}
            <section className="grid grid-cols-1 gap-6 lg:grid-cols-2">
              <div className="space-y-3">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                    {t('markets_tab_gold')}
                  </h2>
                  <button
                    type="button"
                    onClick={() => setTab('gold')}
                    className="text-xs font-semibold text-[var(--color-badge)] hover:underline cursor-pointer whitespace-nowrap"
                  >
                    {t('markets_tab_gold')} →
                  </button>
                </div>
                <div className="overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-card)]">
                  {loadingLatest && goldPrices.length === 0 ? (
                    <TableSkeleton rows={3} />
                  ) : goldPrices.length === 0 ? (
                    <div className="px-5 py-7">
                      <p className="text-sm font-semibold text-[var(--color-ink)]">
                        {t('markets_gold_empty_title')}
                      </p>
                      <p className="mt-1 text-xs leading-relaxed text-[var(--color-muted)]">
                        {t('markets_gold_empty_desc')}
                      </p>
                    </div>
                  ) : (
                    <div className="overflow-x-auto">
                      <table className="w-full border-collapse text-sm">
                        <thead>
                          <tr className="border-b border-[var(--color-line)] text-xs font-medium text-[var(--color-muted)]">
                            <th className="px-4 py-2.5 text-left">{t('markets_col_market')}</th>
                            <th className="px-4 py-2.5 text-right">{t('markets_col_buy')}</th>
                            <th className="px-4 py-2.5 text-right">{t('markets_col_sell')}</th>
                            <th className="px-4 py-2.5 text-right">{t('markets_col_spot')}</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-[var(--color-line)]/70">
                          {goldPrices.slice(0, 5).map((g) => (
                            <tr key={`${g.id}-${g.sourceName}`} className="hover:bg-[var(--color-field)]/50">
                              <td className="px-4 py-2.5">
                                <div className="font-medium capitalize text-[var(--color-ink)]">
                                  {g.market}
                                </div>
                                <div className="text-[11px] text-[var(--color-muted)]">
                                  {[g.purity, g.unit].filter(Boolean).join(' · ')}
                                </div>
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                                {formatCurrencyAmount(g.buyPrice, g.currency)}
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                                {formatCurrencyAmount(g.sellPrice, g.currency)}
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono font-semibold tabular-nums text-[var(--color-ink)]">
                                {formatCurrencyAmount(g.spotPrice, g.currency)}
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </div>
                  )}
                </div>
              </div>

              <div className="space-y-3">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                    {t('markets_tab_fx')}
                  </h2>
                  <button
                    type="button"
                    onClick={() => setTab('fx')}
                    className="text-xs font-semibold text-[var(--color-badge)] hover:underline cursor-pointer whitespace-nowrap"
                  >
                    {t('markets_tab_fx')} →
                  </button>
                </div>
                <div className="overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-card)]">
                  {loadingLatest && fxRates.length === 0 ? (
                    <TableSkeleton rows={3} />
                  ) : fxRates.length === 0 ? (
                    <div className="px-5 py-7">
                      <p className="text-sm font-semibold text-[var(--color-ink)]">
                        {t('markets_fx_empty_title')}
                      </p>
                      <p className="mt-1 text-xs leading-relaxed text-[var(--color-muted)]">
                        {t('markets_fx_empty_desc')}
                      </p>
                    </div>
                  ) : (
                    <div className="overflow-x-auto">
                      <table className="w-full border-collapse text-sm">
                        <thead>
                          <tr className="border-b border-[var(--color-line)] text-xs font-medium text-[var(--color-muted)]">
                            <th className="px-4 py-2.5 text-left">{t('markets_col_pair')}</th>
                            <th className="px-4 py-2.5 text-right">{t('markets_col_buy')}</th>
                            <th className="px-4 py-2.5 text-right">{t('markets_col_sell')}</th>
                            <th className="px-4 py-2.5 text-right">{t('markets_col_mid')}</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-[var(--color-line)]/70">
                          {fxRates.slice(0, 5).map((r) => (
                            <tr
                              key={`${r.id}-${r.baseCurrency}-${r.targetCurrency}`}
                              className="hover:bg-[var(--color-field)]/50"
                            >
                              <td className="px-4 py-2.5">
                                <div className="font-mono font-semibold text-[var(--color-ink)]">
                                  {r.baseCurrency}/{r.targetCurrency}
                                </div>
                                {r.sourceName && (
                                  <div className="text-[11px] text-[var(--color-muted)]">
                                    {formatSourceLabel(r.sourceName)}
                                  </div>
                                )}
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                                {formatRate(r.buyRate)}
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                                {formatRate(r.sellRate)}
                              </td>
                              <td className="px-4 py-2.5 text-right font-mono font-semibold tabular-nums text-[var(--color-ink)]">
                                {formatRate(r.midRate)}
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </div>
                  )}
                </div>
              </div>
            </section>

            {/* Unified Market News Section */}
            <section className="space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <h2 className="text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                  {t('markets_news_heading')}
                </h2>
                <div className="flex flex-wrap items-center gap-2">
                  <div className="inline-flex items-center gap-0.5 rounded-lg bg-[var(--color-field)] p-1">
                    {(
                      [
                        { id: 'all', label: t('markets_all') },
                        { id: 'gold', label: t('markets_tab_gold') },
                        { id: 'crypto', label: t('markets_tab_crypto') },
                        { id: 'exchange-rates', label: t('markets_tab_fx') },
                      ] as const
                    ).map((f) => (
                      <button
                        key={f.id}
                        type="button"
                        onClick={() => setNewsFilter(f.id)}
                        className={`rounded-md px-2.5 py-1 text-xs font-medium transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                          newsFilter === f.id
                            ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-sm'
                            : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                        }`}
                      >
                        {f.label}
                      </button>
                    ))}
                  </div>

                  <select
                    aria-label={t('markets_news_lang_all')}
                    value={newsLang}
                    onChange={(e) => setNewsLang(e.target.value as MarketNewsLang)}
                    className="h-8 rounded-lg border border-[var(--color-line)] bg-[var(--color-card)] px-2.5 text-xs text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none"
                  >
                    <option value="all">{t('markets_news_lang_all')}</option>
                    <option value="en">{t('markets_news_lang_en')}</option>
                    <option value="km">{t('markets_news_lang_km')}</option>
                  </select>
                </div>
              </div>

              <MarketNewsList
                articles={overviewNews}
                loading={loadingNews}
                error={newsError}
                emptyText={t('markets_news_empty')}
                onRetry={() => void fetchNews()}
                retryLabel={t('retry')}
                locale={language}
                kindLabel={kindLabel}
              />
            </section>
          </div>
        )}

        {/* GOLD TAB */}
        {activeTab === 'gold' && (
          <div className="mt-6 space-y-6">
            <div className="inline-flex items-center gap-1 rounded-lg bg-[var(--color-field)] p-1">
              {(
                [
                  { id: 'all', label: t('markets_all') },
                  { id: 'world', label: t('markets_market_world') },
                  { id: 'cambodia', label: t('markets_market_cambodia') },
                ] as const
              ).map((m) => (
                <button
                  key={m.id}
                  type="button"
                  onClick={() => setGoldMarketFilter(m.id)}
                  className={`rounded-md px-3 py-1.5 text-xs font-medium transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                    goldMarketFilter === m.id
                      ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-sm'
                      : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                  }`}
                >
                  {m.label}
                </button>
              ))}
            </div>

            <div className="overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-card)]">
              {loadingLatest && goldPrices.length === 0 ? (
                <TableSkeleton rows={4} />
              ) : goldPrices.length === 0 ? (
                <div className="px-6 py-10 text-center">
                  <p className="text-sm font-semibold text-[var(--color-ink)]">
                    {t('markets_gold_empty_title')}
                  </p>
                  <p className="mx-auto mt-1 max-w-md text-xs leading-relaxed text-[var(--color-muted)]">
                    {t('markets_gold_empty_desc')}
                  </p>
                </div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full min-w-[700px] border-collapse text-sm">
                    <thead>
                      <tr className="border-b border-[var(--color-line)] text-xs font-medium text-[var(--color-muted)]">
                        <th className="px-4 py-2.5 text-left">{t('markets_col_market')}</th>
                        <th className="px-4 py-2.5 text-left">{t('markets_col_purity')}</th>
                        <th className="px-4 py-2.5 text-left">{t('markets_col_unit')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_buy')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_sell')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_spot')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_usd_gram')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_updated')}</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--color-line)]/70">
                      {goldPrices.map((g) => (
                        <tr key={`${g.id}-${g.sourceName}`} className="hover:bg-[var(--color-field)]/50">
                          <td className="px-4 py-2.5">
                            <div className="font-semibold capitalize text-[var(--color-ink)]">
                              {g.market}
                            </div>
                            {g.sourceName && (
                              <div className="text-[11px] text-[var(--color-muted)]">
                                {formatSourceLabel(g.sourceName)}
                              </div>
                            )}
                          </td>
                          <td className="px-4 py-2.5 font-mono text-xs text-[var(--color-ink)]">
                            {g.purity || '—'}
                          </td>
                          <td className="px-4 py-2.5 text-xs text-[var(--color-muted)]">
                            {g.unit || '—'}
                          </td>
                          <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                            {formatCurrencyAmount(g.buyPrice, g.currency)}
                          </td>
                          <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                            {formatCurrencyAmount(g.sellPrice, g.currency)}
                          </td>
                          <td className="px-4 py-2.5 text-right font-mono font-semibold tabular-nums text-[var(--color-ink)]">
                            {formatCurrencyAmount(g.spotPrice, g.currency)}
                          </td>
                          <td className="px-4 py-2.5 text-right font-mono text-xs tabular-nums text-[var(--color-muted)]">
                            {formatUsd(g.pricePerGramUsd)}
                          </td>
                          <td className="px-4 py-2.5 text-right text-xs tabular-nums text-[var(--color-muted)]">
                            {formatMarketTimestamp(g.quotedAt ?? g.scrapedAt, language)}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>

            <MarketHistoryChart
              title={`${t('markets_tab_gold')} · ${t('markets_history_title')}`}
              points={goldChartPoints}
              loading={goldHistoryLoading}
              emptyText={t('markets_history_empty')}
              singlePointText={t('markets_history_single_point')}
              highLabel={t('markets_history_high')}
              lowLabel={t('markets_history_low')}
              latestLabel={t('markets_history_latest')}
              changeLabel={t('markets_history_change')}
              formatValue={formatUsd}
              accentColor="#D97706"
            />

            <section className="space-y-3">
              <h2 className="text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                {t('markets_tab_gold')} · {t('markets_news_heading')}
              </h2>
              <MarketNewsList
                articles={goldNews}
                loading={loadingNews}
                error={newsError}
                emptyText={t('markets_news_empty')}
                onRetry={() => void fetchNews()}
                retryLabel={t('retry')}
                locale={language}
                kindLabel={kindLabel}
              />
            </section>
          </div>
        )}

        {/* CRYPTO TAB */}
        {activeTab === 'crypto' && (
          <div className="mt-6 space-y-6">
            <div className="overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-card)]">
              {loadingLatest && cryptoPrices.length === 0 ? (
                <TableSkeleton rows={6} />
              ) : filteredCrypto.length === 0 ? (
                <div className="px-6 py-10 text-center">
                  <p className="text-sm font-semibold text-[var(--color-ink)]">
                    {t('markets_crypto_empty_title')}
                  </p>
                  <p className="mx-auto mt-1 max-w-md text-xs text-[var(--color-muted)]">
                    {t('markets_crypto_empty_desc')}
                  </p>
                </div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full min-w-[740px] border-collapse text-sm">
                    <thead>
                      <tr className="border-b border-[var(--color-line)] text-xs font-medium text-[var(--color-muted)]">
                        <th className="px-4 py-2.5 text-left">{t('markets_col_asset')}</th>
                        <th className="px-4 py-2.5 text-right">
                          <button
                            type="button"
                            onClick={() => toggleCryptoSort('priceUsd')}
                            className="inline-flex items-center gap-1 hover:text-[var(--color-ink)] cursor-pointer"
                          >
                            <span>{t('markets_col_price_usd')}</span>
                            <ArrowUpDown className="h-3 w-3" />
                          </button>
                        </th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_price_khr')}</th>
                        <th className="px-4 py-2.5 text-right">
                          <button
                            type="button"
                            onClick={() => toggleCryptoSort('change24hPct')}
                            className="inline-flex items-center gap-1 hover:text-[var(--color-ink)] cursor-pointer"
                          >
                            <span>{t('markets_col_change_24h')}</span>
                            <ArrowUpDown className="h-3 w-3" />
                          </button>
                        </th>
                        <th className="px-4 py-2.5 text-right">
                          <button
                            type="button"
                            onClick={() => toggleCryptoSort('marketCapUsd')}
                            className="inline-flex items-center gap-1 hover:text-[var(--color-ink)] cursor-pointer"
                          >
                            <span>{t('markets_col_market_cap')}</span>
                            <ArrowUpDown className="h-3 w-3" />
                          </button>
                        </th>
                        <th className="px-4 py-2.5 text-right">
                          <button
                            type="button"
                            onClick={() => toggleCryptoSort('volume24hUsd')}
                            className="inline-flex items-center gap-1 hover:text-[var(--color-ink)] cursor-pointer"
                          >
                            <span>{t('markets_col_volume_24h')}</span>
                            <ArrowUpDown className="h-3 w-3" />
                          </button>
                        </th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_source')}</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--color-line)]/70">
                      {filteredCrypto.map((coin) => {
                        const isSelected = coin.symbol === selectedCryptoSymbol;
                        return (
                          <tr
                            key={`${coin.sourceName}-${coin.symbol}`}
                            onClick={() => setSelectedCryptoSymbol(coin.symbol)}
                            className={`cursor-pointer transition-colors ${
                              isSelected
                                ? 'bg-[var(--color-accent-soft)]/60'
                                : 'hover:bg-[var(--color-field)]/55'
                            }`}
                          >
                            <td className="px-4 py-2.5">
                              <div className="flex items-baseline gap-2">
                                <span className="font-semibold text-[var(--color-ink)]">
                                  {coin.name}
                                </span>
                                <span className="font-mono text-xs text-[var(--color-muted)]">
                                  {coin.symbol}
                                </span>
                              </div>
                            </td>
                            <td className="px-4 py-2.5 text-right font-mono font-semibold tabular-nums text-[var(--color-ink)]">
                              {formatUsd(coin.priceUsd)}
                            </td>
                            <td className="px-4 py-2.5 text-right font-mono text-xs tabular-nums text-[var(--color-muted)]">
                              {formatKhr(coin.priceKhr)}
                            </td>
                            <td className="px-4 py-2.5 text-right">
                              <ChangeIndicator value={coin.change24hPct} />
                            </td>
                            <td className="px-4 py-2.5 text-right font-mono text-xs tabular-nums text-[var(--color-ink)]">
                              {formatCompactUsd(coin.marketCapUsd)}
                            </td>
                            <td className="px-4 py-2.5 text-right font-mono text-xs tabular-nums text-[var(--color-muted)]">
                              {formatCompactUsd(coin.volume24hUsd)}
                            </td>
                            <td className="px-4 py-2.5 text-right text-xs text-[var(--color-muted)]">
                              {formatSourceLabel(coin.sourceName)}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>

            {selectedCryptoItem && (
              <MarketHistoryChart
                title={`${selectedCryptoItem.name} (${selectedCryptoItem.symbol}) · ${t('markets_history_title')}`}
                subtitle={[
                  formatSourceLabel(selectedCryptoItem.sourceName),
                  formatMarketTimestamp(
                    selectedCryptoItem.quotedAt ?? selectedCryptoItem.scrapedAt,
                    language,
                  ),
                ]
                  .filter(Boolean)
                  .join(' · ')}
                points={cryptoChartPoints}
                loading={cryptoHistoryLoading}
                emptyText={t('markets_history_empty')}
                singlePointText={t('markets_history_single_point')}
                highLabel={t('markets_history_high')}
                lowLabel={t('markets_history_low')}
                latestLabel={t('markets_history_latest')}
                changeLabel={t('markets_history_change')}
                formatValue={formatUsd}
              />
            )}

            <section className="space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h2 className="text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                  {t('markets_tab_crypto')} · {t('markets_news_heading')}
                </h2>
                <select
                  aria-label={t('markets_news_lang_all')}
                  value={newsLang}
                  onChange={(e) => setNewsLang(e.target.value as MarketNewsLang)}
                  className="h-8 rounded-lg border border-[var(--color-line)] bg-[var(--color-card)] px-2.5 text-xs text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none"
                >
                  <option value="all">{t('markets_news_lang_all')}</option>
                  <option value="en">{t('markets_news_lang_en')}</option>
                  <option value="km">{t('markets_news_lang_km')}</option>
                </select>
              </div>
              <MarketNewsList
                articles={cryptoNews}
                loading={loadingNews}
                error={newsError}
                emptyText={t('markets_news_empty')}
                onRetry={() => void fetchNews()}
                retryLabel={t('retry')}
                locale={language}
                kindLabel={kindLabel}
              />
            </section>
          </div>
        )}

        {/* EXCHANGE RATES TAB */}
        {activeTab === 'fx' && (
          <div className="mt-6 space-y-6">
            <FxQuickConverter
              rates={fxRates}
              title={t('markets_converter_title')}
              amountLabel={t('markets_converter_amount')}
              resultLabel={t('markets_converter_result')}
            />

            <div className="overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-card)]">
              {loadingLatest && fxRates.length === 0 ? (
                <TableSkeleton rows={5} />
              ) : filteredFx.length === 0 ? (
                <div className="px-6 py-10 text-center">
                  <p className="text-sm font-semibold text-[var(--color-ink)]">
                    {t('markets_fx_empty_title')}
                  </p>
                  <p className="mx-auto mt-1 max-w-md text-xs leading-relaxed text-[var(--color-muted)]">
                    {t('markets_fx_empty_desc')}
                  </p>
                </div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full min-w-[640px] border-collapse text-sm">
                    <thead>
                      <tr className="border-b border-[var(--color-line)] text-xs font-medium text-[var(--color-muted)]">
                        <th className="px-4 py-2.5 text-left">{t('markets_col_pair')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_buy')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_sell')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_mid')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_source')}</th>
                        <th className="px-4 py-2.5 text-right">{t('markets_col_updated')}</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--color-line)]/70">
                      {filteredFx.map((r) => {
                        const isSelected =
                          selectedFxPair?.base === r.baseCurrency &&
                          selectedFxPair?.target === r.targetCurrency;
                        return (
                          <tr
                            key={`${r.id}-${r.baseCurrency}-${r.targetCurrency}`}
                            onClick={() =>
                              setSelectedFxPair({
                                base: r.baseCurrency,
                                target: r.targetCurrency,
                              })
                            }
                            className={`cursor-pointer transition-colors ${
                              isSelected
                                ? 'bg-[var(--color-accent-soft)]/60'
                                : 'hover:bg-[var(--color-field)]/55'
                            }`}
                          >
                            <td className="px-4 py-2.5 font-mono font-semibold text-[var(--color-ink)]">
                              {r.baseCurrency} / {r.targetCurrency}
                            </td>
                            <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                              {formatRate(r.buyRate)}
                            </td>
                            <td className="px-4 py-2.5 text-right font-mono tabular-nums text-[var(--color-ink)]">
                              {formatRate(r.sellRate)}
                            </td>
                            <td className="px-4 py-2.5 text-right font-mono font-semibold tabular-nums text-[var(--color-ink)]">
                              {formatRate(r.midRate)}
                            </td>
                            <td className="px-4 py-2.5 text-right text-xs text-[var(--color-muted)]">
                              {formatSourceLabel(r.sourceName)}
                            </td>
                            <td className="px-4 py-2.5 text-right text-xs tabular-nums text-[var(--color-muted)]">
                              {formatMarketTimestamp(r.quotedAt ?? r.scrapedAt, language)}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>

            {selectedFxPair && (
              <MarketHistoryChart
                title={`${selectedFxPair.base}/${selectedFxPair.target} · ${t('markets_history_title')}`}
                points={fxChartPoints}
                loading={fxHistoryLoading}
                emptyText={t('markets_history_empty')}
                singlePointText={t('markets_history_single_point')}
                highLabel={t('markets_history_high')}
                lowLabel={t('markets_history_low')}
                latestLabel={t('markets_history_latest')}
                changeLabel={t('markets_history_change')}
                formatValue={formatRate}
              />
            )}

            <section className="space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h2 className="text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                  {t('markets_tab_fx')} · {t('markets_news_heading')}
                </h2>
                <select
                  aria-label={t('markets_news_lang_all')}
                  value={newsLang}
                  onChange={(e) => setNewsLang(e.target.value as MarketNewsLang)}
                  className="h-8 rounded-lg border border-[var(--color-line)] bg-[var(--color-card)] px-2.5 text-xs text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none"
                >
                  <option value="all">{t('markets_news_lang_all')}</option>
                  <option value="en">{t('markets_news_lang_en')}</option>
                  <option value="km">{t('markets_news_lang_km')}</option>
                </select>
              </div>
              <MarketNewsList
                articles={fxNews}
                loading={loadingNews}
                error={newsError}
                emptyText={t('markets_news_empty')}
                onRetry={() => void fetchNews()}
                retryLabel={t('retry')}
                locale={language}
                kindLabel={kindLabel}
              />
            </section>
          </div>
        )}
      </div>
    </div>
  );
}
