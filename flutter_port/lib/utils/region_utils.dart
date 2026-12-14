import 'dart:ui' show PlatformDispatcher;

import '../core/translations.dart';
import '../models/models.dart';

class RegionInfo {
  const RegionInfo({
    required this.countryCode,
    required this.isCambodia,
    required this.defaultLanguage,
    required this.source,
  });

  final String? countryCode;
  final bool isCambodia;
  final LanguageCode defaultLanguage;
  final String source;
}

final RegExp _khmerScriptRe = RegExp(r'[\u1780-\u17FF]');
final RegExp _latinLetterRe = RegExp(r'[A-Za-z]');
const Set<String> _invalidCountryCodes = {
  'XX',
  'T1',
  'ZZ',
  'UNKNOWN',
  'NONE',
  'N/A',
};

String? normalizeCountryCode(Object? raw) {
  if (raw == null) return null;
  final trimmed = raw.toString().trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(trimmed)) return null;
  if (_invalidCountryCodes.contains(trimmed)) return null;
  return trimmed;
}

LanguageCode detectDeviceRegionLanguage({
  String? countryCode,
  String? languageCode,
}) {
  final locale = PlatformDispatcher.instance.locale;
  final effectiveCountry = normalizeCountryCode(countryCode ?? locale.countryCode);
  if (effectiveCountry == 'KH') {
    return LanguageCode.km;
  }
  final effectiveLang = (languageCode ?? locale.languageCode).trim().toLowerCase();
  if (effectiveLang == 'km') {
    return LanguageCode.km;
  }
  return LanguageCode.en;
}

RegionInfo? parseRegionResponse(Object? raw) {
  final map = asMap(raw);
  if (map == null) return null;
  final countryCode = normalizeCountryCode(map['countryCode'] ?? map['country_code']);
  final isCambodiaRaw = map['isCambodia'] ?? map['is_cambodia'];
  final isCambodia = isCambodiaRaw is bool ? isCambodiaRaw : countryCode == 'KH';
  final rawLang = toStr(map['defaultLanguage'] ?? map['default_language'])?.trim().toLowerCase();
  final defaultLanguage = rawLang == 'km'
      ? LanguageCode.km
      : rawLang == 'en'
          ? LanguageCode.en
          : (isCambodia ? LanguageCode.km : LanguageCode.en);
  final source = toStr(map['source'])?.trim().toLowerCase() ??
      (countryCode != null ? 'header' : 'fallback');
  return RegionInfo(
    countryCode: countryCode,
    isCambodia: isCambodia,
    defaultLanguage: defaultLanguage,
    source: source,
  );
}

bool isArticlePrincipallyEnglish(ArticleData article) {
  final combined = '${article.title ?? ''} ${article.summary ?? ''}'.trim();
  if (combined.isEmpty) return false;
  final khmerCount = _khmerScriptRe.allMatches(combined).length;
  final latinCount = _latinLetterRe.allMatches(combined).length;
  if (latinCount < 10) return false;
  return khmerCount <= 3 && khmerCount / (khmerCount + latinCount) <= 0.1;
}

List<ArticleData> filterEnglishArticles(List<ArticleData> articles) {
  return articles.where(isArticlePrincipallyEnglish).toList();
}

List<ArticleData> filterKhmerArticles(List<ArticleData> articles) {
  return articles
      .where(
        (article) => _khmerScriptRe.hasMatch(
          '${article.title ?? ''} ${article.summary ?? ''}',
        ),
      )
      .toList();
}
