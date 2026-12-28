import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';

/// Checks whether a given ad placement / slotKey currently resolves to at least
/// one renderable ad slot so callers (e.g. horizontal carousels) can avoid
/// allocating empty separators when ads are disabled or unavailable.
bool hasRenderableAdSlot(
  PublicAdsConfig? config, {
  required AdPlacementArea placement,
  String? slotKey,
}) {
  final List<PublicAdSlot> slots;
  if (slotKey != null && slotKey.trim().isNotEmpty) {
    final matched = getSlotByKey(config, slotKey);
    slots = matched != null ? [matched] : const <PublicAdSlot>[];
  } else {
    slots = getSlotsForPlacement(config, placement);
  }
  for (final slot in slots) {
    final spec = resolveSlotRenderSpec(config, slot);
    if (spec == null) continue;
    final safeHtml = _extractRenderableHtml(spec.slot.adCode);
    if (spec.hasAdSenseIds || safeHtml != null) {
      return true;
    }
  }
  return false;
}

/// Live sponsored display ad slot backed by `GET /ads`.
/// Automatically collapses to `SizedBox.shrink()` when ads are disabled
/// globally, by admin, or by user preference.
class DisplayAdSlot extends StatelessWidget {
  const DisplayAdSlot({
    super.key,
    required this.placement,
    this.slotKey,
    this.compact = false,
    this.occurrenceIndex,
    this.maxSlots,
    this.width,
    this.height,
  });

  final AdPlacementArea placement;
  final String? slotKey;
  final bool compact;
  final int? occurrenceIndex;
  final int? maxSlots;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final state = context.appState;
    if (!state.isOnline || state.language != LanguageCode.en) {
      return const SizedBox.shrink();
    }
    final config = state.adsConfig;
    final List<PublicAdSlot> slots;
    if (slotKey != null && slotKey!.trim().isNotEmpty) {
      final matched = getSlotByKey(config, slotKey!);
      slots = matched != null ? [matched] : const <PublicAdSlot>[];
    } else {
      slots = getSlotsForPlacement(config, placement);
    }
    if (slots.isEmpty) {
      return const SizedBox.shrink();
    }

    final List<PublicAdSlot> visibleSlots;
    if (occurrenceIndex != null) {
      visibleSlots = [slots[occurrenceIndex! % slots.length]];
    } else if (maxSlots != null && maxSlots! > 0) {
      visibleSlots = slots.take(maxSlots!).toList();
    } else {
      visibleSlots = slots;
    }

    final isFixedBox = width != null || height != null;
    final cards = <Widget>[];
    for (final slot in visibleSlots) {
      final spec = resolveSlotRenderSpec(config, slot);
      if (spec == null) continue;
      final safeHtml = _extractRenderableHtml(spec.slot.adCode);
      if (!spec.hasAdSenseIds && safeHtml == null) continue;
      final card = _AdUnitCard(
        spec: spec,
        safeHtml: safeHtml,
        compact: compact,
        fillHeight: height != null,
      );
      if (isFixedBox) {
        cards.add(
          SizedBox(
            width: width,
            height: height,
            child: card,
          ),
        );
      } else {
        cards.add(
          Padding(
            padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
            child: card,
          ),
        );
      }
    }

    if (cards.isEmpty) return const SizedBox.shrink();
    if (isFixedBox && cards.length == 1) {
      return cards.first;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: cards,
    );
  }
}

class InFeedAdUnit extends StatelessWidget {
  const InFeedAdUnit({
    super.key,
    this.occurrenceIndex = 0,
  });

  final int occurrenceIndex;

  @override
  Widget build(BuildContext context) {
    return DisplayAdSlot(
      placement: AdPlacementArea.inFeed,
      slotKey: 'feed_inline',
      occurrenceIndex: occurrenceIndex,
      compact: true,
    );
  }
}

String? _extractRenderableHtml(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  // Strip active/unsafe HTML elements and inline handlers before rendering
  final stripped = trimmed
      .replaceAll(
        RegExp(
          r'<(script|style|iframe|object|embed|form|svg)\b[^<]*(?:(?!</\1>)<[^<]*)*</\1>',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(r'<ins\b[^<]*(?:(?!</ins>)<[^<]*)*</ins>',
            caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'<(iframe|object|embed|link|meta|base|input|button)\b[^>]*>',
            caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'''\s+on[a-z]+\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)''',
            caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(
          r'''(href|src)\s*=\s*(?:"\s*(?:javascript|vbscript|data):[^"]*"|'\s*(?:javascript|vbscript|data):[^']*')''',
          caseSensitive: false,
        ),
        '',
      )
      .trim();
  return stripped.isNotEmpty ? stripped : null;
}

class _AdUnitCard extends StatelessWidget {
  const _AdUnitCard({
    required this.spec,
    required this.safeHtml,
    required this.compact,
    this.fillHeight = false,
  });

  final SafeAdSlotRenderSpec spec;
  final String? safeHtml;
  final bool compact;
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    final bodyContent = safeHtml != null
        ? HtmlWidget(
            safeHtml!,
            textStyle: TextStyle(fontSize: 13, color: c.ink, height: 1.45),
            onTapUrl: (url) async {
              final safe = toSafeHttpUrl(url);
              if (safe == null) return false;
              return launchUrl(
                Uri.parse(safe),
                mode: LaunchMode.externalApplication,
              );
            },
          )
        : Row(
            children: [
              Icon(Icons.campaign_outlined, size: 18, color: c.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  spec.hasAdSenseIds
                      ? '${spec.label} · ${spec.format.toUpperCase()}'
                      : spec.label,
                  maxLines: fillHeight ? 3 : null,
                  overflow: fillHeight ? TextOverflow.ellipsis : null,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.muted,
                  ),
                ),
              ),
            ],
          );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(fillHeight ? 18 : 14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            fillHeight ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: c.line),
                ),
                child: Text(
                  state.t('advertisement').toUpperCase(),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: c.muted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  spec.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (fillHeight)
            Flexible(
              child: ClipRect(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: bodyContent,
                ),
              ),
            )
          else
            bodyContent,
        ],
      ),
    );
  }
}
