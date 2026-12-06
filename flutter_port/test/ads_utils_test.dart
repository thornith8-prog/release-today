import 'package:flutter_test/flutter_test.dart';
import 'package:release_today/models/models.dart';
import 'package:release_today/utils/ads_utils.dart';

const Map<String, Object?> _liveAdsPayload = {
  'code': 0,
  'status': 'success',
  'message': 'Ads configuration retrieved successfully.',
  'data': {
    'ads_enabled': true,
    'global_ads_enabled': true,
    'user_ads_enabled': true,
    'admin_ads_disabled': false,
    'publisher_id': 'pub-3094525193493279',
    'auto_ads_enabled': false,
    'head_script_code':
        '<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-3094525193493279" crossorigin="anonymous"></script>\n'
        '<ins class="adsbygoogle" style="display:block" data-ad-format="fluid" data-ad-layout-key="-fb+5w+4e-db+86" data-ad-client="ca-pub-3094525193493279" data-ad-slot="2744518067"></ins>\n'
        '<script>(adsbygoogle = window.adsbygoogle || []).push({});</script>',
    'slots': [
      {
        'id': 2,
        'slot_key': 'feed_inline',
        'name': 'News Feed Inline',
        'placement': 'feed',
        'ad_unit_id': null,
        'ad_format': 'fluid',
        'ad_code':
            '<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-3094525193493279" crossorigin="anonymous"></script>',
        'display_order': 2,
      },
    ],
  },
};

void main() {
  group('ads_utils', () {
    test('parses live /ads payload and resolves inFeed slot for MoreScreen and ResultsScreen', () {
      final config = PublicAdsConfig.fromJson(_liveAdsPayload);
      final feedSlots = getSlotsForPlacement(config, AdPlacementArea.inFeed);

      expect(feedSlots.length, 1);
      expect(feedSlots.first.slotKey, 'feed_inline');

      final spec = resolveSlotRenderSpec(config, feedSlots.first);
      expect(spec, isNotNull);
      expect(spec!.clientId, 'ca-pub-3094525193493279');
      expect(spec.slotId, '2744518067');
      expect(spec.format, 'fluid');
      expect(spec.layoutKey, '-fb+5w+4e-db+86');
      expect(spec.hasAdSenseIds, isTrue);
    });

    test('extracts custom slot ID and layout key from head_script_code when slot omits ad_unit_id', () {
      final base = PublicAdsConfig.fromJson(_liveAdsPayload);
      final updated = base.copyWith(
        headScriptCode:
            '<ins class="adsbygoogle" data-ad-format="fluid" data-ad-layout-key="-ab+1c+2d-ef+99" data-ad-client="ca-pub-3094525193493279" data-ad-slot="9876543210"></ins>',
      );

      final spec = resolveSlotRenderSpec(updated, updated.slots.first);
      expect(spec, isNotNull);
      expect(spec!.slotId, '9876543210');
      expect(spec.layoutKey, '-ab+1c+2d-ef+99');
      expect(spec.format, 'fluid');
    });

    test('returns empty slots and null spec when ads are disabled', () {
      final base = PublicAdsConfig.fromJson(_liveAdsPayload);

      expect(
        getSlotsForPlacement(base.copyWith(adsEnabled: false), AdPlacementArea.inFeed),
        isEmpty,
      );
      expect(
        getSlotsForPlacement(base.copyWith(userAdsEnabled: false), AdPlacementArea.inFeed),
        isEmpty,
      );
      expect(
        getSlotsForPlacement(base.copyWith(adminAdsDisabled: true), AdPlacementArea.inFeed),
        isEmpty,
      );
      expect(
        resolveSlotRenderSpec(base.copyWith(adsEnabled: false), base.slots.first),
        isNull,
      );
    });
  });
}
