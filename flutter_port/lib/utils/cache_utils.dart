import 'dart:convert';

class ParsedCacheEntry<T> {
  const ParsedCacheEntry({
    required this.data,
    required this.updatedAt,
    required this.isFresh,
  });

  final T data;
  final int updatedAt;
  final bool isFresh;
}

bool isCacheEntryFresh(int updatedAtMs, int ttlMs, [int? nowMs]) {
  if (ttlMs <= 0) return false;
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final age = now - updatedAtMs;
  return age >= 0 && age < ttlMs;
}

bool isCacheEntryUsable(int updatedAtMs, int maxAgeMs, [int? nowMs]) {
  if (maxAgeMs <= 0) return false;
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final age = now - updatedAtMs;
  return age >= 0 && age <= maxAgeMs;
}

String serializeCacheEnvelope(Object? data, [int? nowMs]) {
  return jsonEncode({
    'v': 1,
    'updatedAt': nowMs ?? DateTime.now().millisecondsSinceEpoch,
    'data': data,
  });
}

ParsedCacheEntry<T>? parseCacheEnvelope<T>(
  String? raw, {
  required int ttlMs,
  required int maxAgeMs,
  required T? Function(Object? rawData) decode,
  int? nowMs,
}) {
  if (raw == null || raw.isEmpty) return null;
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  try {
    final parsed = jsonDecode(raw);
    if (parsed is! Map) return null;
    if (parsed['v'] != 1) return null;
    final updatedAt = parsed['updatedAt'];
    if (updatedAt is! int) return null;
    if (!isCacheEntryUsable(updatedAt, maxAgeMs, now)) return null;
    final decoded = decode(parsed['data']);
    if (decoded == null) return null;
    return ParsedCacheEntry<T>(
      data: decoded,
      updatedAt: updatedAt,
      isFresh: isCacheEntryFresh(updatedAt, ttlMs, now),
    );
  } catch (_) {
    return null;
  }
}

bool isPublicCacheableApiPath(String rawPath) {
  final pathOnly = rawPath.split('?').first.trim();
  if (!pathOnly.startsWith('/') ||
      pathOnly.contains('..') ||
      pathOnly.contains('\\')) {
    return false;
  }
  final normalized =
      pathOnly.length > 1 ? pathOnly.replaceAll(RegExp(r'/+$'), '') : pathOnly;
  if (normalized == '/ads') return true;
  if (normalized == '/recommendations' ||
      normalized.startsWith('/recommendations/')) {
    return true;
  }
  if (normalized == '/partners' || normalized.startsWith('/partners/')) {
    return true;
  }
  if (normalized == '/settings' || normalized.startsWith('/settings/')) {
    return true;
  }
  return false;
}
