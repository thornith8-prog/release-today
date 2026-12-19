import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';

String _formatPartnerDomain(String? rawUrl) {
  if (rawUrl == null || rawUrl.trim().isEmpty) return '';
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null || uri.host.isEmpty) return '';
  return uri.host.replaceFirst(RegExp(r'^www\.', caseSensitive: false), '');
}

Future<void> showPartnerDetailDialog(
  BuildContext context,
  PartnerItem partner,
) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => PartnerDetailDialog(partner: partner),
  );
}

class PartnerDetailDialog extends StatelessWidget {
  const PartnerDetailDialog({
    super.key,
    required this.partner,
  });

  final PartnerItem partner;

  Future<void> _visitWebsite(BuildContext context, String safeUrl) async {
    final ok = await launchUrl(
      Uri.parse(safeUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      context.appStateRead.showToast(
        context.appStateRead.t('could_not_open_link'),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final safeUrl = toSafeHttpUrl(partner.url);
    final domain = safeUrl != null ? _formatPartnerDomain(safeUrl) : '';
    final name = (partner.name ?? '').trim();
    final title = name.isNotEmpty
        ? name
        : (domain.isNotEmpty ? domain : 'Partner');
    final description = (partner.description ?? '').trim();
    final safeLogo = toSafeHttpUrl(partner.logoUrl);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 500,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.line),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(65),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: c.card,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.line),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(14),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: safeLogo != null
                            ? CachedNetworkImage(
                                imageUrl: safeLogo,
                                fit: BoxFit.contain,
                                memCacheWidth: 120,
                                memCacheHeight: 120,
                                errorWidget: (_, __, ___) => Center(
                                  child: Text(
                                    title.substring(0, 1).toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: c.ink,
                                    ),
                                  ),
                                ),
                              )
                            : Center(
                                child: name.isNotEmpty
                                    ? Text(
                                        name.substring(0, 1).toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: c.ink,
                                        ),
                                      )
                                    : Icon(
                                        Icons.public_rounded,
                                        size: 24,
                                        color: c.muted,
                                      ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.t('truth_by_partner').toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                                color: c.badge,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                                height: 1.28,
                              ),
                            ),
                            if (domain.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                domain,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: c.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, size: 20, color: c.muted),
                      tooltip: state.t('close'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: c.line, height: 1),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.line),
                  ),
                  child: SelectableText(
                    description.isNotEmpty
                        ? description
                        : state.t('no_partner_description'),
                    style: TextStyle(
                      fontSize: 14,
                      color: c.ink,
                      height: 1.55,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(color: c.line),
                        backgroundColor: c.card,
                        foregroundColor: c.ink,
                      ),
                      child: Text(
                        state.t('close'),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (safeUrl != null)
                      FilledButton.icon(
                        onPressed: () => _visitWebsite(context, safeUrl),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: Text(
                          state.t('visit_website'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
