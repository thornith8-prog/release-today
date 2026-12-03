import '../models/models.dart';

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
  final String label;
  final bool hasAdSenseIds;

  const SafeAdSlotRenderSpec({
    required this.slot,
    required this.placement,
    required this.clientId,
    required this.slotId,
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
  return trimmed;
}

String? normalizeAdSlotId(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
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
  ],
  AdPlacementArea.articleTop: [
    'article_top',
    'detail_top',
    'article_header',
  ],
  AdPlacementArea.articleBottom: [
    'article_bottom',
    'detail_bottom',
    'article_footer',
  ],
  AdPlacementArea.sidebar: [
    'sidebar',
    'side',
    'left_sidebar',
    'nav_sidebar',
  ],
  AdPlacementArea.inFeed: [
    'in_feed',
    'infeed',
    'feed',
    'results',
    'search_results',
  ],
};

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
  final clientId = normalizeAdClientId(config.publisherId);
  final slotId = normalizeAdSlotId(slot.adUnitId);
  return SafeAdSlotRenderSpec(
    slot: slot,
    placement: normalizeAdPlacement(slot.placement),
    clientId: clientId,
    slotId: slotId,
    label: slot.name.trim().isNotEmpty ? slot.name.trim() : 'Sponsored',
    hasAdSenseIds: clientId != null && slotId != null,
  );
}
