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
