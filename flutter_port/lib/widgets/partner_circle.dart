import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';

class PartnerCircle extends StatelessWidget {
  const PartnerCircle({
    super.key,
    required this.partner,
  });

  final PartnerItem partner;

  Future<void> _openPartner(BuildContext context) async {
    final safe = toSafeHttpUrl(partner.url);
    if (safe == null) return;
    final ok = await launchUrl(
      Uri.parse(safe),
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
    final name = (partner.name ?? '').trim();
    final safeLogo = toSafeHttpUrl(partner.logoUrl);

    return RepaintBoundary(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
      onTap: () => _openPartner(context),
      child: SizedBox(
        width: 82,
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                    blurRadius: 10,
                    offset: const Offset(0, 3),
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
                        errorWidget: (_, __, ___) => Icon(
                          Icons.verified_outlined,
                          size: 24,
                          color: c.muted,
                        ),
                      )
                    : Icon(
                        Icons.verified_outlined,
                        size: 24,
                        color: c.muted,
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              name.isNotEmpty ? name : 'Partner',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: c.ink,
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class PartnerCard extends StatelessWidget {
  const PartnerCard({
    super.key,
    required this.partner,
    this.onTap,
  });

  final PartnerItem partner;
  final VoidCallback? onTap;

  String _formatDomain(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return '';
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.host.isEmpty) return '';
    return uri.host.replaceFirst(RegExp(r'^www\.', caseSensitive: false), '');
  }

  Future<void> _openPartner(BuildContext context) async {
    final safe = toSafeHttpUrl(partner.url);
    if (safe == null) return;
    final ok = await launchUrl(
      Uri.parse(safe),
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
    final name = (partner.name ?? '').trim();
    final description = (partner.description ?? '').trim();
    final safeLogo = toSafeHttpUrl(partner.logoUrl);
    final domain = _formatDomain(partner.url);
    final hasUrl = toSafeHttpUrl(partner.url) != null;

    return RepaintBoundary(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap ?? (hasUrl ? () => _openPartner(context) : null),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: c.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.line),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: safeLogo != null
                      ? CachedNetworkImage(
                          imageUrl: safeLogo,
                          fit: BoxFit.contain,
                          memCacheWidth: 96,
                          memCacheHeight: 96,
                          errorWidget: (_, __, ___) => Center(
                            child: Text(
                              name.isNotEmpty
                                  ? name.substring(0, 1).toUpperCase()
                                  : 'P',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: Icon(
                            Icons.public_rounded,
                            size: 20,
                            color: c.muted,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name.isNotEmpty
                                ? name
                                : (domain.isNotEmpty ? domain : 'Partner'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                        ),
                        if (hasUrl) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => _openPartner(context),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 1,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    domain.isNotEmpty ? domain : 'Visit',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: c.badge,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(
                                    Icons.open_in_new_rounded,
                                    size: 12,
                                    color: c.badge,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.38,
                          color: c.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
