import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme.dart';
import '../../widgets/brand_logo.dart';

/// 1) Conversation header for `lib/features/results/chat_page.dart`
///    - Shows `BrandLogo` + unclamped multi-line prompt/topic title (`softWrap: true`).
class ChatConversationHeader extends StatelessWidget {
  const ChatConversationHeader({
    super.key,
    required this.prompt,
  });

  final String prompt;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.line.withValues(alpha: 0.7))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: BrandLogo(size: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'app_name'.tr,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                if (prompt.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    prompt.trim(),
                    softWrap: true, // Never clamp prompt title to 1 line
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                      color: p.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 2) Assistant turn header for `lib/features/results/chat_widgets.dart`
class ChatAssistantHeader extends StatelessWidget {
  const ChatAssistantHeader({
    super.key,
    required this.resultCount,
    this.onRetry,
  });

  final int resultCount;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.line.withValues(alpha: 0.6))),
      ),
      child: Row(
        children: [
          const BrandLogo(size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'app_name'.tr,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                if (resultCount > 0) ...[
                  Text('·', style: TextStyle(fontSize: 12, color: p.muted)),
                  Text(
                    'results_count'.trParams({'count': '$resultCount'}),
                    style: TextStyle(
                      fontSize: 12,
                      color: p.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onRetry != null)
            IconButton(
              onPressed: onRetry,
              tooltip: 'retry'.tr,
              icon: Icon(Icons.refresh_rounded, size: 18, color: p.muted),
            ),
        ],
      ),
    );
  }
}

/// 3) TopBar & Sidebar brand lockup (`lib/features/shell/top_bar.dart` & `sidebar.dart`)
class BrandTitleLockup extends StatelessWidget {
  const BrandTitleLockup({
    super.key,
    this.logoSize = 28,
    this.onTap,
  });

  final double logoSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandLogo(size: logoSize),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'app_name'.tr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: p.ink,
            ),
          ),
        ),
      ],
    );

    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: row,
      ),
    );
  }
}
