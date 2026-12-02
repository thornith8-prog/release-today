import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme.dart';
import '../../widgets/brand_logo.dart';

/// Drop-in Chat AI focal greeting + clickable starter prompt grid for `home_page.dart`.
///
/// Place below the Latest News carousel and Partners strip inside your scrollable HomePage.
class HomeChatHero extends StatelessWidget {
  const HomeChatHero({
    super.key,
    required this.onSelectPrompt,
  });

  final ValueChanged<String> onSelectPrompt;

  static const List<String> _starterKeys = [
    'starter_prompt_1',
    'starter_prompt_2',
    'starter_prompt_3',
    'starter_prompt_4',
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const BrandLogo(size: 48),
          ),
          const SizedBox(height: 14),
          Text(
            'find_latest_news'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: MediaQuery.sizeOf(context).width >= 640 ? 32 : 24,
              fontWeight: FontWeight.w600,
              height: 1.2,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(
              'ai_news_subtitle'.tr,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.5,
                color: p.muted,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 560;
                final itemWidth = twoCols
                    ? (constraints.maxWidth - 10) / 2
                    : constraints.maxWidth;

                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _starterKeys.map((key) {
                    final label = key.tr;
                    return SizedBox(
                      width: itemWidth,
                      child: InkWell(
                        onTap: () => onSelectPrompt(label),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.line),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  label,
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
                                    color: p.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.north_east_rounded,
                                size: 16,
                                color: p.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
