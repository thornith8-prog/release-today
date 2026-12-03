import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { parsePublicAdsConfig, parseUserAdPreference } from '../types/models';
import {
  DEFAULT_ADSENSE_CLIENT,
  DEFAULT_FEED_AD_SLOT,
  DEFAULT_FEED_LAYOUT_KEY,
  extractSafeClientFromSnippet,
  getSlotsForPlacement,
  normalizeAdPlacement,
  resolveSlotRenderSpec,
} from './adsUtils';

describe('adsUtils', () => {
  const livePayload = {
    code: 0,
    status: 'success',
    message: 'Ads configuration retrieved successfully.',
    data: {
      ads_enabled: true,
      global_ads_enabled: true,
      user_ads_enabled: true,
      admin_ads_disabled: false,
      publisher_id: null,
      auto_ads_enabled: false,
      head_script_code: '',
      slots: [
        {
          id: 2,
          slot_key: 'feed_inline',
          name: 'News Feed Inline',
          placement: 'feed',
          ad_unit_id: null,
          ad_format: 'fluid',
          ad_code:
            '<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-3094525193493279"\n     crossorigin="anonymous"></script>',
          display_order: 2,
        },
      ],
    },
  };

  it('parses live GET /ads payload and resolves feed_inline slot safely', () => {
    const config = parsePublicAdsConfig(livePayload);
    assert.equal(config.adsEnabled, true);
    assert.equal(config.slots.length, 1);

    const feedSlots = getSlotsForPlacement(config, 'feed');
    assert.equal(feedSlots.length, 1);
    assert.equal(feedSlots[0].slotKey, 'feed_inline');

    const spec = resolveSlotRenderSpec(config, feedSlots[0]);
    assert.equal(spec.clientId, 'ca-pub-3094525193493279');
    assert.equal(spec.slotId, DEFAULT_FEED_AD_SLOT);
    assert.equal(spec.format, 'fluid');
    assert.equal(spec.layoutKey, DEFAULT_FEED_LAYOUT_KEY);
    assert.equal(
      spec.scriptSrc,
      'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-3094525193493279',
    );
  });

  it('returns no slots for any placement when ads_enabled is false', () => {
    const disabled = parsePublicAdsConfig({
      ...livePayload,
      data: { ...livePayload.data, ads_enabled: false },
    });
    assert.deepEqual(getSlotsForPlacement(disabled, 'feed'), []);
    assert.deepEqual(getSlotsForPlacement(disabled, 'header'), []);
    assert.deepEqual(getSlotsForPlacement(disabled, 'sidebar'), []);
  });

  it('extracts custom AdSense <ins> attributes from full snippet', () => {
    const config = parsePublicAdsConfig({
      data: {
        ads_enabled: true,
        global_ads_enabled: true,
        user_ads_enabled: true,
        admin_ads_disabled: false,
        publisher_id: 'ca-pub-1234567890123456',
        slots: [
          {
            id: 7,
            slot_key: 'header_banner',
            name: 'Top Banner',
            placement: 'header',
            ad_unit_id: '9876543210',
            ad_format: 'horizontal',
            ad_code:
              '<ins class="adsbygoogle" data-ad-client="ca-pub-1234567890123456" data-ad-slot="1122334455" data-ad-format="auto" data-full-width-responsive="true"></ins>',
            display_order: 1,
          },
        ],
      },
    });

    const headerSlots = getSlotsForPlacement(config, 'header');
    assert.equal(headerSlots.length, 1);
    const spec = resolveSlotRenderSpec(config, headerSlots[0]);
    assert.equal(spec.clientId, 'ca-pub-1234567890123456');
    // Structured ad_unit_id takes priority over snippet slot if both are valid
    assert.equal(spec.slotId, '9876543210');
    assert.equal(spec.format, 'auto');
    assert.equal(spec.fullWidthResponsive, 'true');
  });

  it('rejects untrusted script origins and XSS payloads in ad_code', () => {
    assert.equal(
      extractSafeClientFromSnippet(
        '<script src="https://evil.example/ads.js?client=ca-pub-9999999999999999"></script>',
      ),
      null,
    );
    assert.equal(
      extractSafeClientFromSnippet('<script>alert("xss")</script>'),
      null,
    );

    const maliciousConfig = parsePublicAdsConfig({
      data: {
        ads_enabled: true,
        global_ads_enabled: true,
        user_ads_enabled: true,
        admin_ads_disabled: false,
        slots: [
          {
            id: 9,
            slot_key: 'sidebar_box',
            name: 'Sidebar',
            placement: 'sidebar',
            ad_unit_id: 'javascript:alert(1)',
            ad_format: '"><script>alert(1)</script>',
            ad_code: '<img src=x onerror=alert(1) data-ad-client="evil">',
            display_order: 1,
          },
        ],
      },
    });
    const spec = resolveSlotRenderSpec(maliciousConfig, maliciousConfig.slots[0]);
    assert.equal(spec.clientId, DEFAULT_ADSENSE_CLIENT);
    assert.equal(spec.slotId, null);
    assert.equal(spec.format, 'auto');
  });

  it('normalizes placement aliases and parses user ad preference', () => {
    assert.equal(normalizeAdPlacement('in-feed'), 'feed');
    assert.equal(normalizeAdPlacement('article_inline'), 'in_article');
    assert.equal(normalizeAdPlacement('top_banner'), 'header');
    assert.equal(normalizeAdPlacement('unknown_place'), null);

    const pref = parseUserAdPreference({
      data: {
        user_id: 'u-1',
        user_ads_enabled: false,
        admin_ads_disabled: false,
        global_ads_enabled: true,
        effective_ads_enabled: false,
        note: null,
      },
    });
    assert.equal(pref.userId, 'u-1');
    assert.equal(pref.userAdsEnabled, false);
    assert.equal(pref.effectiveAdsEnabled, false);
  });
});
