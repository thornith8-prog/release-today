import '../models/models.dart';

class MarketHistoryPoint {
  const MarketHistoryPoint({
    required this.timestampMs,
    required this.value,
    required this.rawTime,
  });

  final int timestampMs;
  final double value;
  final String rawTime;
}

String _withThousands(String intPart) {
  final negative = intPart.startsWith('-');
  final digits = negative ? intPart.substring(1) : intPart;
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buf.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buf.write(',');
    }
  }
  return negative ? '-${buf.toString()}' : buf.toString();
}

String _formatFixedGrouped(double value, int decimals) {
  final fixed = value.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final grouped = _withThousands(parts[0]);
  if (parts.length == 1) return grouped;
  return '$grouped.${parts[1]}';
}

String formatUsd(double? value) {
  if (value == null || !value.isFinite) return '—';
  final abs = value.abs();
  final decimals = abs >= 100
      ? 2
      : abs >= 1
          ? 2
          : abs >= 0.01
              ? 4
              : 6;
  final sign = value < 0 ? '-' : '';
  return '$sign\$${_formatFixedGrouped(abs, decimals)}';
}

String formatKhr(double? value) {
  if (value == null || !value.isFinite) return '—';
  return '${_formatFixedGrouped(value.roundToDouble(), 0)} ៛';
}

String formatCurrencyAmount(double? value, String currency) {
  if (value == null || !value.isFinite) return '—';
  final code = currency.trim().toUpperCase();
  if (code == 'USD') return formatUsd(value);
  if (code == 'KHR') return formatKhr(value);
  final decimals = value.abs() >= 100 ? 2 : 4;
  return '${_formatFixedGrouped(value, decimals)} $code';
}

String formatRate(double? value) {
  if (value == null || !value.isFinite) return '—';
  final abs = value.abs();
  final decimals = abs >= 100
      ? 2
      : abs >= 1
          ? 4
          : 6;
  return _formatFixedGrouped(value, decimals);
}

String formatCompactUsd(double? value) {
  if (value == null || !value.isFinite) return '—';
  final abs = value.abs();
  final sign = value < 0 ? '-' : '';
  if (abs >= 1e12) return '$sign\$${(abs / 1e12).toStringAsFixed(2)}T';
  if (abs >= 1e9) return '$sign\$${(abs / 1e9).toStringAsFixed(2)}B';
  if (abs >= 1e6) return '$sign\$${(abs / 1e6).toStringAsFixed(2)}M';
  if (abs >= 1e3) return '$sign\$${(abs / 1e3).toStringAsFixed(1)}K';
  return formatUsd(value);
}

String formatSignedPercent(double? value) {
  if (value == null || !value.isFinite) return '—';
  final sign = value > 0 ? '+' : '';
  return '$sign${value.toStringAsFixed(2)}%';
}

String formatSourceLabel(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '—';
  return raw
      .trim()
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .split(RegExp(r'\s+'))
      .map((word) {
        if (word.isEmpty) return word;
        final lower = word.toLowerCase();
        if (lower == 'nbc' ||
            lower == 'fx' ||
            lower == 'usd' ||
            lower == 'khr') {
          return word.toUpperCase();
        }
        return '${word[0].toUpperCase()}${word.substring(1)}';
      })
      .join(' ');
}

DateTime? parseMarketDateTime(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  return DateTime.tryParse(raw.trim())?.toLocal();
}

String formatMarketTimestamp(String? raw) {
  final dt = parseMarketDateTime(raw);
  if (dt == null) return '';
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  final month = _monthShort(dt.month);
  return '$month ${dt.day}, $hh:$mm';
}

String formatMarketDateShort(String? raw) {
  final dt = parseMarketDateTime(raw);
  if (dt == null) return '';
  return '${_monthShort(dt.month)} ${dt.day}';
}

String _monthShort(int m) {
  const names = [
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
  return names[(m - 1).clamp(0, 11)];
}

String? getLatestMarketTimestamp(List<String?> values) {
  String? bestRaw;
  int bestMs = -1;
  for (final raw in values) {
    final dt = parseMarketDateTime(raw);
    if (dt == null) continue;
    final ms = dt.millisecondsSinceEpoch;
    if (ms > bestMs) {
      bestMs = ms;
      bestRaw = raw;
    }
  }
  return bestRaw;
}

List<MarketHistoryPoint> buildCryptoHistorySeries(List<CryptoPriceItem> items) {
  final points = <MarketHistoryPoint>[];
  for (final item in items) {
    final value = item.priceUsd;
    final rawTime = (item.quotedAt != null && item.quotedAt!.isNotEmpty)
        ? item.quotedAt!
        : item.scrapedAt;
    final dt = parseMarketDateTime(rawTime);
    if (value == null || !value.isFinite || dt == null) continue;
    points.add(
      MarketHistoryPoint(
        timestampMs: dt.millisecondsSinceEpoch,
        value: value,
        rawTime: rawTime,
      ),
    );
  }
  points.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
  return points;
}

List<MarketHistoryPoint> buildGoldHistorySeries(List<GoldPriceItem> items) {
  final points = <MarketHistoryPoint>[];
  for (final item in items) {
    final value = item.primaryPrice;
    final rawTime = (item.quotedAt != null && item.quotedAt!.isNotEmpty)
        ? item.quotedAt!
        : item.scrapedAt;
    final dt = parseMarketDateTime(rawTime);
    if (value == null || !value.isFinite || dt == null) continue;
    points.add(
      MarketHistoryPoint(
        timestampMs: dt.millisecondsSinceEpoch,
        value: value,
        rawTime: rawTime,
      ),
    );
  }
  points.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
  return points;
}

List<MarketHistoryPoint> buildExchangeRateHistorySeries(
  List<ExchangeRateItem> items,
) {
  final points = <MarketHistoryPoint>[];
  for (final item in items) {
    final value = item.primaryRate;
    final rawTime = (item.quotedAt != null && item.quotedAt!.isNotEmpty)
        ? item.quotedAt!
        : item.scrapedAt;
    final dt = parseMarketDateTime(rawTime);
    if (value == null || !value.isFinite || dt == null) continue;
    points.add(
      MarketHistoryPoint(
        timestampMs: dt.millisecondsSinceEpoch,
        value: value,
        rawTime: rawTime,
      ),
    );
  }
  points.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
  return points;
}

List<CryptoPriceItem> sortCryptoByMarketCap(List<CryptoPriceItem> items) {
  final copy = List<CryptoPriceItem>.from(items);
  copy.sort((a, b) {
    final mcA = a.marketCapUsd ?? -1;
    final mcB = b.marketCapUsd ?? -1;
    if (mcA != mcB) return mcB.compareTo(mcA);
    return a.symbol.compareTo(b.symbol);
  });
  return copy;
}

List<MarketNewsArticle> mergeMarketNews(List<List<MarketNewsArticle>> lists) {
  final seen = <String>{};
  final merged = <MarketNewsArticle>[];
  for (final list in lists) {
    for (final article in list) {
      final key = (article.url != null && article.url!.isNotEmpty)
          ? 'url:${article.url}'
          : (article.id != null
              ? '${article.marketKind.key}:${article.id}'
              : 'title:${article.title}');
      if (seen.contains(key)) continue;
      seen.add(key);
      merged.add(article);
    }
  }
  merged.sort((a, b) {
    final tA = parseMarketDateTime(a.publishedAt ?? a.scrapedAt)
            ?.millisecondsSinceEpoch ??
        0;
    final tB = parseMarketDateTime(b.publishedAt ?? b.scrapedAt)
            ?.millisecondsSinceEpoch ??
        0;
    return tB.compareTo(tA);
  });
  return merged;
}

double? getBestExchangeRate(ExchangeRateItem item) => item.primaryRate;
