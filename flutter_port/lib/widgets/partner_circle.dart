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
                color: c.surface,
                shape: BoxShape.circle,
                border: Border.all(color: c.line),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(14),
                    blurRadius: 8,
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
