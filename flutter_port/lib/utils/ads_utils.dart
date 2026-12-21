import '../models/models.dart';

const String kDefaultAdSenseClient = 'ca-pub-3094525193493279';
const String kDefaultFeedAdSlot = '2744518067';
const String kDefaultFeedLayoutKey = '-fb+5w+4e-db+86';

const Set<String> _allowedFormats = {
  'auto',
  'fluid',
  'horizontal',
  'vertical',
  'rectangle',
  'autorelaxed',
};

const Set<String> _allowedLayouts = {'in-article'};

final RegExp _layoutKeyRe = RegExp(r'^[A-Za-z0-9+_-]{4,40}$');
final RegExp _slotIdRe = RegExp(r'^\d{5,20}$');

enum AdPlacementArea {
  homeBanner,
  articleTop,
  articleBottom,
  sidebar,
  inFeed,
}

class SafeAdSlotRenderSpec {
  final PublicAdSlot slot;
  final String placement;
  final String? clientId;
  final String? slotId;
  final String format;
  final String? layout;
  final String? layoutKey;
  final String? fullWidthResponsive;
  final String label;
  final bool hasAdSenseIds;

  const SafeAdSlotRenderSpec({
    required this.slot,
    required this.placement,
    required this.clientId,
    required this.slotId,
    required this.format,
    this.layout,
    this.layoutKey,
    this.fullWidthResponsive,
    required this.label,
    required this.hasAdSenseIds,
  });
}

String? normalizeAdClientId(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  if (RegExp(r'^ca-pub-\d{8,24}$').hasMatch(trimmed)) {
    return trimmed;
  }
  if (RegExp(r'^pub-\d{8,24}$').hasMatch(trimmed)) {
    return 'ca-$trimmed';
  }
  if (RegExp(r'^\d{8,24}$').hasMatch(trimmed)) {
    return 'ca-pub-$trimmed';
  }
  return null;
}

String? normalizeAdSlotId(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return _slotIdRe.hasMatch(trimmed) ? trimmed : null;
}

String normalizeAdPlacement(String? value) {
  return (value ?? '')
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s-]+'), '_');
}

String placementAreaKey(AdPlacementArea area) {
  switch (area) {
    case AdPlacementArea.homeBanner:
      return 'home_banner';
    case AdPlacementArea.articleTop:
      return 'article_top';
    case AdPlacementArea.articleBottom:
      return 'article_bottom';
    case AdPlacementArea.sidebar:
      return 'sidebar';
    case AdPlacementArea.inFeed:
      return 'in_feed';
  }
}

const Map<AdPlacementArea, List<String>> _placementAliases = {
  AdPlacementArea.homeBanner: [
    'home_banner',
    'home',
    'banner',
    'top_banner',
    'header',
    'top',
    'home_top',
    'banner_top',
  ],
  AdPlacementArea.articleTop: [
    'article_top',
    'detail_top',
    'article_header',
    'in_article',
    'article',
    'article_inline',
    'detail',
  ],
  AdPlacementArea.articleBottom: [
    'article_bottom',
    'detail_bottom',
    'article_footer',
    'footer',
    'bottom',
    'bottom_banner',
    'home_bottom',
  ],
  AdPlacementArea.sidebar: [
    'sidebar',
    'side',
    'left_sidebar',
    'right_sidebar',
    'nav_sidebar',
    'rail',
  ],
  AdPlacementArea.inFeed: [
    'in_feed',
    'infeed',
    'feed',
    'feed_inline',
    'news_feed',
    'home_feed',
    'results',
    'search_results',
  ],
};

String? _extractAttr(String snippet, String attrName) {
  if (snippet.isEmpty) return null;
  final pattern = RegExp(
    '\\b${RegExp.escape(attrName)}\\s*=\\s*["\']([^"\']+)["\']',
    caseSensitive: false,
  );
  final match = pattern.firstMatch(snippet);
  final val = match?.group(1)?.trim();
  return (val != null && val.isNotEmpty) ? val : null;
}

String? _extractClientFromSnippet(String snippet) {
  final attr = normalizeAdClientId(_extractAttr(snippet, 'data-ad-client'));
  if (attr != null) return attr;
  final queryMatch = RegExp(
    'adsbygoogle\\.js\\?[^"\']*client=(ca-pub-\\d{8,24})',
    caseSensitive: false,
  ).firstMatch(snippet);
  return normalizeAdClientId(queryMatch?.group(1));
}

bool _isFeedPlacement(PublicAdSlot slot) {
  final aliases = _placementAliases[AdPlacementArea.inFeed] ?? const [];
  final p = normalizeAdPlacement(slot.placement);
  final k = normalizeAdPlacement(slot.slotKey);
  return aliases.contains(p) || aliases.contains(k);
}

bool _isInArticlePlacement(PublicAdSlot slot) {
  final p = normalizeAdPlacement(slot.placement);
  return p == 'in_article' ||
      p == 'article' ||
      p == 'article_inline' ||
      p == 'article_top' ||
      p == 'article_bottom';
}

List<PublicAdSlot> getSlotsForPlacement(
  PublicAdsConfig? config,
  AdPlacementArea placement,
) {
  if (config == null ||
      !config.adsEnabled ||
      !config.globalAdsEnabled ||
      !config.userAdsEnabled ||
      config.adminAdsDisabled) {
    return const <PublicAdSlot>[];
  }
  final accepted =
      _placementAliases[placement] ?? <String>[placementAreaKey(placement)];
  final matched = config.slots.where((slot) {
    final normalizedPlacement = normalizeAdPlacement(slot.placement);
    final normalizedKey = normalizeAdPlacement(slot.slotKey);
    final normalizedName = normalizeAdPlacement(slot.name);
    return accepted.contains(normalizedPlacement) ||
        accepted.contains(normalizedKey) ||
        accepted.contains(normalizedName) ||
        normalizedPlacement.contains(placementAreaKey(placement));
  }).toList();

  matched.sort((a, b) {
    final cmp = a.displayOrder.compareTo(b.displayOrder);
    return cmp != 0 ? cmp : a.id.compareTo(b.id);
  });
  return matched;
}

PublicAdSlot? getSlotByKey(
  PublicAdsConfig? config,
  String slotKey,
) {
  if (config == null ||
      !config.adsEnabled ||
      !config.globalAdsEnabled ||
      !config.userAdsEnabled ||
      config.adminAdsDisabled) {
    return null;
  }
  final target = slotKey.trim().toLowerCase();
  if (target.isEmpty) return null;
  for (final slot in config.slots) {
    if (slot.slotKey.trim().toLowerCase() == target) {
      return slot;
    }
  }
  return null;
}

SafeAdSlotRenderSpec? resolveSlotRenderSpec(
  PublicAdsConfig? config,
  PublicAdSlot slot,
) {
  if (config == null ||
      !config.adsEnabled ||
      !config.globalAdsEnabled ||
      !config.userAdsEnabled ||
      config.adminAdsDisabled) {
    return null;
  }

  final snippet = slot.adCode;
  final headSnippet = config.headScriptCode;

  final clientId = _extractClientFromSnippet(snippet) ??
      normalizeAdClientId(config.publisherId) ??
      _extractClientFromSnippet(headSnippet) ??
      kDefaultAdSenseClient;

  final snippetFormat =
      (_extractAttr(snippet, 'data-ad-format') ?? '').toLowerCase();
  final configuredFormat = slot.adFormat.trim().toLowerCase();
  final headFormat =
      (_extractAttr(headSnippet, 'data-ad-format') ?? '').toLowerCase();

  final format = _allowedFormats.contains(snippetFormat)
      ? snippetFormat
      : _allowedFormats.contains(configuredFormat)
          ? configuredFormat
          : _allowedFormats.contains(headFormat)
              ? headFormat
              : 'auto';

  var slotId = normalizeAdSlotId(slot.adUnitId) ??
      normalizeAdSlotId(_extractAttr(snippet, 'data-ad-slot')) ??
      normalizeAdSlotId(_extractAttr(headSnippet, 'data-ad-slot'));
  if (slotId == null && _isFeedPlacement(slot)) {
    slotId = kDefaultFeedAdSlot;
  }

  final snippetLayout =
      (_extractAttr(snippet, 'data-ad-layout') ?? '').toLowerCase();
  final headLayout =
      (_extractAttr(headSnippet, 'data-ad-layout') ?? '').toLowerCase();
  final layout = _allowedLayouts.contains(snippetLayout)
      ? snippetLayout
      : _allowedLayouts.contains(headLayout)
          ? headLayout
          : (_isInArticlePlacement(slot) && format == 'fluid')
              ? 'in-article'
              : null;

  final snippetLayoutKey = _extractAttr(snippet, 'data-ad-layout-key') ?? '';
  final headLayoutKey = _extractAttr(headSnippet, 'data-ad-layout-key') ?? '';
  String? layoutKey = _layoutKeyRe.hasMatch(snippetLayoutKey)
      ? snippetLayoutKey
      : (_layoutKeyRe.hasMatch(headLayoutKey) &&
              format == 'fluid' &&
              layout == null)
          ? headLayoutKey
          : null;
  if (layoutKey == null &&
      format == 'fluid' &&
      layout == null &&
      slotId == kDefaultFeedAdSlot) {
    layoutKey = kDefaultFeedLayoutKey;
  }

  final rawFullWidth = (_extractAttr(snippet, 'data-full-width-responsive') ??
          _extractAttr(headSnippet, 'data-full-width-responsive'))
      ?.toLowerCase();
  final fullWidthResponsive =
      (rawFullWidth == 'true' || rawFullWidth == 'false')
          ? rawFullWidth
          : (format != 'fluid' ? 'true' : null);

  return SafeAdSlotRenderSpec(
    slot: slot,
    placement: normalizeAdPlacement(slot.placement),
    clientId: clientId,
    slotId: slotId,
    format: format,
    layout: layout,
    layoutKey: layoutKey,
    fullWidthResponsive: fullWidthResponsive,
    label: slot.name.trim().isNotEmpty ? slot.name.trim() : 'Sponsored',
    hasAdSenseIds: clientId.isNotEmpty && slotId != null,
  );
}

const String kAdSenseMetaTagName = 'google-adsense-account';
const String kAdSenseCertAuthorityId = 'f08c47fec0942fa0';

enum AdSenseCheckStatus {
  verified,
  mismatch,
  missing,
  defaultFallback,
  unavailable,
}

class AdsTxtCheckResult {
  const AdsTxtCheckResult({
    required this.status,
    this.matchedLine,
    this.foundPublisherId,
  });

  final AdSenseCheckStatus status;
  final String? matchedLine;
  final String? foundPublisherId;
}

class AdSenseVerificationReport {
  const AdSenseVerificationReport({
    required this.expectedClientId,
    required this.metaClientId,
    required this.metaTagStatus,
    required this.configClientId,
    required this.configStatus,
    required this.overallStatus,
    required this.metaTagHtml,
    required this.adsTxtEntry,
  });

  final String expectedClientId;
  final String? metaClientId;
  final AdSenseCheckStatus metaTagStatus;
  final String? configClientId;
  final AdSenseCheckStatus configStatus;
  final AdSenseCheckStatus overallStatus;
  final String metaTagHtml;
  final String adsTxtEntry;
}

String clientIdToAdsTxtPubId([String? clientId]) {
  final normalized = normalizeAdClientId(clientId) ?? kDefaultAdSenseClient;
  return normalized.replaceFirst(RegExp(r'^ca-', caseSensitive: false), '');
}

String buildAdsTxtEntry([String? clientId]) {
  return 'google.com, ${clientIdToAdsTxtPubId(clientId)}, DIRECT, $kAdSenseCertAuthorityId';
}

String buildAdSenseMetaTagHtml([String? clientId]) {
  final normalized = normalizeAdClientId(clientId) ?? kDefaultAdSenseClient;
  return '<meta name="$kAdSenseMetaTagName" content="$normalized">';
}

String? getConfiguredAdClient(PublicAdsConfig? config) {
  if (config == null) return null;
  final direct = normalizeAdClientId(config.publisherId);
  if (direct != null) return direct;
  final head = _extractClientFromSnippet(config.headScriptCode);
  if (head != null) return head;
  for (final slot in config.slots) {
    final fromSlot = _extractClientFromSnippet(slot.adCode);
    if (fromSlot != null) return fromSlot;
  }
  return null;
}

AdsTxtCheckResult parseAdsTxtForPublisher(
  String adsTxtContent, [
  String? expectedClientId,
]) {
  final expectedPubId = clientIdToAdsTxtPubId(expectedClientId).toLowerCase();
  String? fallbackPubId;
  String? fallbackLine;

  for (final rawLine in adsTxtContent.split(RegExp(r'\r?\n'))) {
    final uncommented = rawLine.split('#').first.trim();
    if (uncommented.isEmpty) continue;
    final fields = uncommented.split(',').map((p) => p.trim()).toList();
    if (fields.length < 3) continue;

    final domain = fields[0].toLowerCase();
    final pubId = fields[1].toLowerCase();
    final relationship = fields[2].toUpperCase();
    final certId = fields.length > 3 ? fields[3].toLowerCase() : '';

    if (domain != 'google.com' || relationship != 'DIRECT') continue;
    if (pubId == expectedPubId &&
        (certId.isEmpty || certId == kAdSenseCertAuthorityId)) {
      return AdsTxtCheckResult(
        status: AdSenseCheckStatus.verified,
        matchedLine: uncommented,
        foundPublisherId: 'ca-$pubId',
      );
    }
    if (fallbackPubId == null && RegExp(r'^pub-\d{8,24}$').hasMatch(pubId)) {
      fallbackPubId = 'ca-$pubId';
      fallbackLine = uncommented;
    }
  }

  if (fallbackPubId != null) {
    return AdsTxtCheckResult(
      status: AdSenseCheckStatus.mismatch,
      matchedLine: fallbackLine,
      foundPublisherId: fallbackPubId,
    );
  }

  return const AdsTxtCheckResult(status: AdSenseCheckStatus.missing);
}

AdSenseVerificationReport verifyAdSenseMetaTag({
  PublicAdsConfig? config,
  String? expectedClientId,
  String? metaTagContent,
  bool isWebPlatform = false,
}) {
  final expected =
      normalizeAdClientId(expectedClientId) ?? kDefaultAdSenseClient;
  final metaClientId = normalizeAdClientId(metaTagContent);

  final AdSenseCheckStatus metaTagStatus;
  if (metaClientId == expected) {
    metaTagStatus = AdSenseCheckStatus.verified;
  } else if (metaClientId != null) {
    metaTagStatus = AdSenseCheckStatus.mismatch;
  } else if (!isWebPlatform) {
    metaTagStatus = AdSenseCheckStatus.defaultFallback;
  } else {
    metaTagStatus = AdSenseCheckStatus.missing;
  }

  final configClientId = getConfiguredAdClient(config);
  final AdSenseCheckStatus configStatus;
  if (configClientId == null) {
    configStatus = AdSenseCheckStatus.defaultFallback;
  } else if (configClientId == expected) {
    configStatus = AdSenseCheckStatus.verified;
  } else {
    configStatus = AdSenseCheckStatus.mismatch;
  }

  final AdSenseCheckStatus overallStatus;
  if (metaTagStatus == AdSenseCheckStatus.mismatch ||
      configStatus == AdSenseCheckStatus.mismatch) {
    overallStatus = AdSenseCheckStatus.mismatch;
  } else if (metaTagStatus == AdSenseCheckStatus.missing) {
    overallStatus = AdSenseCheckStatus.missing;
  } else {
    overallStatus = AdSenseCheckStatus.verified;
  }

  return AdSenseVerificationReport(
    expectedClientId: expected,
    metaClientId: metaClientId,
    metaTagStatus: metaTagStatus,
    configClientId: configClientId,
    configStatus: configStatus,
    overallStatus: overallStatus,
    metaTagHtml: buildAdSenseMetaTagHtml(expected),
    adsTxtEntry: buildAdsTxtEntry(expected),
  );
}

