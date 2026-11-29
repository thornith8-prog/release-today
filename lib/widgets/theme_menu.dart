import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/theme.dart';

/// Appearance picker (Light / Dark / System), shown at the bottom of the
/// sidebar. Persists the choice through [AppController.setThemeMode].
class ThemeMenuTile extends StatelessWidget {
  const ThemeMenuTile({super.key});

  static const _modes = [
    ('light', Icons.light_mode_outlined, 'theme_light'),
    ('dark', Icons.dark_mode_outlined, 'theme_dark'),
    ('system', Icons.contrast, 'theme_system'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Obx(() {
      final current = AppController.themeMode.value;
      return PopupMenuButton<String>(
        tooltip: 'appearance'.tr,
        onSelected: (mode) =>
            Get.find<AppController>().setThemeMode(mode),
        itemBuilder: (ctx) => [
          for (final (mode, icon, label) in _modes)
            PopupMenuItem(
              value: mode,
              child: Row(
                children: [
                  Icon(icon, size: 18, color: ctx.colors.muted),
                  const SizedBox(width: 10),
                  Expanded(child: Text(label.tr)),
                  if (mode == current)
                    Icon(Icons.check, size: 16, color: ctx.colors.badge),
                ],
              ),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Row(
            children: [
              Icon(
                current == 'dark'
                    ? Icons.dark_mode_outlined
                    : current == 'light'
                        ? Icons.light_mode_outlined
                        : Icons.contrast,
                size: 20,
                color: colors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'appearance'.tr,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              Icon(Icons.unfold_more, size: 16, color: colors.muted),
            ],
          ),
        ),
      );
    });
  }
}
