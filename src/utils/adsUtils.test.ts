import test from 'node:test';
import assert from 'node:assert/strict';
import { parsePublicAdsConfig } from '../types/models';
import { getSlotByKey, getSlotsForPlacement, resolveSlotRenderSpec } from './adsUtils';

const LIVE_ADS_PAYLOAD = {
  code: 0,
  status: 'success',
  message: 'Ads configuration retrieved successfully.',
  data: {
    ads_enabled: true,
    global_ads_enabled: true,
    user_ads_enabled: true,
    admin_ads_disabled: false,
    publisher_id: 'pub-3094525193493279',
    auto_ads_enabled: false,
    head_script_code:
      '<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-3094525193493279" crossorigin="anonymous"></script>\n' +
      '<ins class="adsbygoogle" style="display:block" data-ad-format="fluid" data-ad-layout-key="-fb+5w+4e-db+86" data-ad-client="ca-pub-3094525193493279" data-ad-slot="2744518067"></ins>\n' +
      '<script>(adsbygoogle = window.adsbygoogle || []).push({});</script>',
    slots: [
      {
        id: 2,
        slot_key: 'feed_inline',
        name: 'News Feed Inline',
        placement: 'feed',
        ad_unit_id: null as string | null,
        ad_format: 'fluid',
        ad_code:
          '<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-3094525193493279" crossorigin="anonymous"></script>',
        display_order: 2,
      },
    ],
  },
};

test('parses live /ads payload and matches feed placement for MorePage and ResultsPage', () => {
  const config = parsePublicAdsConfig(LIVE_ADS_PAYLOAD);
  const feedSlots = getSlotsForPlacement(config, 'feed');

  assert.equal(feedSlots.length, 1);
  assert.equal(feedSlots[0].slotKey, 'feed_inline');

  const spec = resolveSlotRenderSpec(config, feedSlots[0]);
  assert.equal(spec.clientId, 'ca-pub-3094525193493279');
  assert.equal(spec.slotId, '2744518067');
  assert.equal(spec.format, 'fluid');
  assert.equal(spec.layoutKey, '-fb+5w+4e-db+86');
});

test('extracts updated slot ID and layout key from head_script_code when slot omits ad_unit_id', () => {
  const customPayload = structuredClone(LIVE_ADS_PAYLOAD);
  customPayload.data.head_script_code =
    '<ins class="adsbygoogle" data-ad-format="fluid" data-ad-layout-key="-ab+1c+2d-ef+99" data-ad-client="ca-pub-3094525193493279" data-ad-slot="9876543210"></ins>';

  const config = parsePublicAdsConfig(customPayload);
  const spec = resolveSlotRenderSpec(config, config.slots[0]);

  assert.equal(spec.slotId, '9876543210');
  assert.equal(spec.layoutKey, '-ab+1c+2d-ef+99');
  assert.equal(spec.format, 'fluid');
});

test('returns no slots when ads are disabled globally, by user, or by admin', () => {
  const base = parsePublicAdsConfig(LIVE_ADS_PAYLOAD);
  assert.equal(getSlotsForPlacement({ ...base, adsEnabled: false }, 'feed').length, 0);
  assert.equal(getSlotsForPlacement({ ...base, userAdsEnabled: false }, 'feed').length, 0);
  assert.equal(getSlotsForPlacement({ ...base, adminAdsDisabled: true }, 'feed').length, 0);
  assert.equal(getSlotByKey({ ...base, adsEnabled: false }, 'feed_inline'), null);
});

test('getSlotByKey strictly selects feed_inline even when other feed slots exist', () => {
  const multiPayload = structuredClone(LIVE_ADS_PAYLOAD);
  multiPayload.data.slots.unshift({
    id: 1,
    slot_key: 'home_feed_other',
    name: 'Other Feed Slot',
    placement: 'feed',
    ad_unit_id: '1111111111',
    ad_format: 'auto',
    ad_code: '',
    display_order: 1,
  });

  const config = parsePublicAdsConfig(multiPayload);
  const exact = getSlotByKey(config, 'feed_inline');
  assert.ok(exact);
  assert.equal(exact.slotKey, 'feed_inline');
  assert.equal(exact.id, 2);

  const spec = resolveSlotRenderSpec(config, exact);
  assert.equal(spec.slotId, '2744518067');
  assert.equal(spec.format, 'fluid');
  assert.equal(spec.layoutKey, '-fb+5w+4e-db+86');
});
