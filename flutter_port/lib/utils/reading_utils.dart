import '../core/translations.dart';
import '../models/models.dart';

enum ReaderFontSize { sm, md, lg }

extension ReaderFontSizeX on ReaderFontSize {
  String get key {
    switch (this) {
      case ReaderFontSize.sm:
        return 'sm';
      case ReaderFontSize.md:
        return 'md';
      case ReaderFontSize.lg:
        return 'lg';
    }
  }

  double get bodyFontSize {
    switch (this) {
      case ReaderFontSize.sm:
        return 14.0;
      case ReaderFontSize.md:
        return 15.5;
      case ReaderFontSize.lg:
        return 17.5;
    }
  }

  static ReaderFontSize fromKey(String? raw) {
    switch (raw) {
      case 'sm':
        return ReaderFontSize.sm;
      case 'lg':
        return ReaderFontSize.lg;
      default:
        return ReaderFontSize.md;
    }
  }
}

class SavedArticleEntry {
  const SavedArticleEntry({
    required this.article,
    required this.savedAtMs,
  });

  final ArticleData article;
  final int savedAtMs;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'article': article.toJson(),
        'saved_at': savedAtMs,
      };

  static SavedArticleEntry? fromJson(Object? raw) {
    final map = asMap(raw);
    if (map == null || map['article'] == null) return null;
    final savedAt = toInt(map['saved_at'] ?? map['savedAt']);
    if (savedAt == null) return null;
    return SavedArticleEntry(
      article: ArticleData.fromJson(map['article']),
      savedAtMs: savedAt,
    );
  }
}

class ReadingHistoryEntry {
  const ReadingHistoryEntry({
    required this.article,
    required this.readAtMs,
  });

  final ArticleData article;
  final int readAtMs;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'article': article.toJson(),
        'read_at': readAtMs,
      };

  static ReadingHistoryEntry? fromJson(Object? raw) {
    final map = asMap(raw);
    if (map == null || map['article'] == null) return null;
    final readAt = toInt(map['read_at'] ?? map['readAt']);
    if (readAt == null) return null;
    return ReadingHistoryEntry(
      article: ArticleData.fromJson(map['article']),
      readAtMs: readAt,
    );
  }
}

const int kMaxSavedArticles = 100;
const int kMaxReadingHistory = 60;

String getArticleStorageKey(ArticleData article) {
  if (article.id != null) {
    return 'id:${article.id}';
  }
  final url = (article.url ?? '').trim().toLowerCase();
  if (url.isNotEmpty) {
    return 'url:$url';
  }
  final title = (article.title ?? '').trim().toLowerCase();
  final source = (article.source ?? '').trim().toLowerCase();
  return 'meta:$title|$source';
}

bool isArticleInSavedList(
  List<SavedArticleEntry> list,
  ArticleData article,
) {
  final key = getArticleStorageKey(article);
  return list.any((entry) => getArticleStorageKey(entry.article) == key);
}

({List<SavedArticleEntry> items, bool saved}) toggleSavedArticleEntry(
  List<SavedArticleEntry> list,
  ArticleData article, {
  int? nowMs,
}) {
  final key = getArticleStorageKey(article);
  final exists =
      list.any((entry) => getArticleStorageKey(entry.article) == key);
  if (exists) {
    return (
      items: list
          .where((entry) => getArticleStorageKey(entry.article) != key)
          .toList(),
      saved: false,
    );
  }
  final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final next = <SavedArticleEntry>[
    SavedArticleEntry(article: article, savedAtMs: ts),
    ...list,
  ];
  return (
    items: next.length > kMaxSavedArticles
        ? next.sublist(0, kMaxSavedArticles)
        : next,
    saved: true,
  );
}

List<ReadingHistoryEntry> recordReadingHistoryEntry(
  List<ReadingHistoryEntry> list,
  ArticleData article, {
  int? nowMs,
}) {
  final key = getArticleStorageKey(article);
  final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final filtered = list
      .where((entry) => getArticleStorageKey(entry.article) != key)
      .toList();
  final next = <ReadingHistoryEntry>[
    ReadingHistoryEntry(article: article, readAtMs: ts),
    ...filtered,
  ];
  return next.length > kMaxReadingHistory
      ? next.sublist(0, kMaxReadingHistory)
      : next;
}

List<ReadingHistoryEntry> removeReadingHistoryEntry(
  List<ReadingHistoryEntry> list,
  ArticleData article,
) {
  final key = getArticleStorageKey(article);
  return list
      .where((entry) => getArticleStorageKey(entry.article) != key)
      .toList();
}

int estimateReadingMinutes(ArticleData article) {
  final parts = <String>[
    if ((article.title ?? '').trim().isNotEmpty) article.title!.trim(),
    if ((article.summary ?? '').trim().isNotEmpty) article.summary!.trim(),
  ];
  final combined = parts.join(' ').trim();
  if (combined.isEmpty) return 1;

  final khmerChars = RegExp(r'[\u1780-\u17FF]').allMatches(combined).length;
  final withoutKhmer = combined.replaceAll(RegExp(r'[\u1780-\u17FF]+'), ' ');
  final latinWords = withoutKhmer
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .length;
  final totalWords = latinWords + (khmerChars / 4.5).round();
  final mins = (totalWords / 200).round();
  return mins < 1 ? 1 : mins;
}

String formatRelativeTime(
  int timestampMs,
  LanguageCode language, {
  int? nowMs,
}) {
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final diffSec = ((now - timestampMs) ~/ 1000).clamp(0, 1 << 31);
  if (diffSec < 60) {
    return language == LanguageCode.km ? 'ថ្មីៗនេះ' : 'Just now';
  }
  final diffMin = diffSec ~/ 60;
  if (diffMin < 60) {
    return language == LanguageCode.km ? '$diffMin នាទីមុន' : '${diffMin}m ago';
  }
  final diffHours = diffMin ~/ 60;
  if (diffHours < 24) {
    return language == LanguageCode.km
        ? '$diffHours ម៉ោងមុន'
        : '${diffHours}h ago';
  }
  final diffDays = diffHours ~/ 24;
  if (diffDays < 30) {
    return language == LanguageCode.km
        ? '$diffDays ថ្ងៃមុន'
        : '${diffDays}d ago';
  }
  final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final day = dt.day.toString().padLeft(2, '0');
  return '$day/${months[dt.month - 1]}/${dt.year}';
}
