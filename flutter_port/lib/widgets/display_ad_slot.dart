import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';

/// Live sponsored display ad slot backed by `GET /ads`.
/// Automatically collapses to `SizedBox.shrink()` when ads are disabled
/// globally, by admin, or by user preference.
class DisplayAdSlot extends StatelessWidget {
  const DisplayAdSlot({
    super.key,
    required this.placement,
    this.compact = false,
    this.occurrenceIndex,
    this.maxSlots,
  });

  final AdPlacementArea placement;
  final bool compact;
  final int? occurrenceIndex;
  final int? maxSlots;

  @override
  Widget build(BuildContext context) {
    final state = context.appState;
    final config = state.adsConfig;
    final slots = getSlotsForPlacement(config, placement);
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

    final cards = <Widget>[];
    for (final slot in visibleSlots) {
      final spec = resolveSlotRenderSpec(config, slot);
      if (spec == null) continue;
      final safeHtml = _extractRenderableHtml(spec.slot.adCode);
      if (!spec.hasAdSenseIds && safeHtml == null) continue;
      cards.add(
        Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
          child: _AdUnitCard(
            spec: spec,
            safeHtml: safeHtml,
            compact: compact,
          ),
        ),
      );
    }

    if (cards.isEmpty) return const SizedBox.shrink();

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
      occurrenceIndex: occurrenceIndex,
      compact: true,
    );
  }
}

String? _extractRenderableHtml(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  // Strip script and AdSense ins tags for safe native HTML rendering
  final stripped = trimmed
      .replaceAll(
        RegExp(r'<script\b[^<]*(?:(?!</script>)<[^<]*)*</script>',
            caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'<ins\b[^<]*(?:(?!</ins>)<[^<]*)*</ins>',
            caseSensitive: false),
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
  });

  final SafeAdSlotRenderSpec spec;
  final String? safeHtml;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          if (safeHtml != null) ...[
            const SizedBox(height: 8),
            HtmlWidget(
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
            ),
          ] else ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.campaign_outlined, size: 18, color: c.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    spec.hasAdSenseIds
                        ? '${spec.label} · ${spec.format.toUpperCase()}'
                        : spec.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.muted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
