import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/theme.dart';

/// Sidebar theme switcher (Light / Dark / System) matching React `ThemeMenuTile`.
class ThemeMenuTile extends StatelessWidget {
  const ThemeMenuTile({super.key});

  IconData _modeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return Icons.dark_mode_outlined;
      case ThemeMode.light:
        return Icons.light_mode_outlined;
      case ThemeMode.system:
        return Icons.contrast_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final app = Get.find<AppController>();

    return Obx(() {
      final current = app.themeMode.value;
      return PopupMenuButton<ThemeMode>(
        tooltip: 'appearance'.tr,
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.line),
        ),
        onSelected: app.setThemeMode,
        itemBuilder: (_) => [
          _item(ThemeMode.light, 'theme_light'.tr, current, p),
          _item(ThemeMode.dark, 'theme_dark'.tr, current, p),
          _item(ThemeMode.system, 'theme_system'.tr, current, p),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          child: Row(
            children: [
              Icon(_modeIcon(current), size: 19, color: p.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'appearance'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: p.ink),
                ),
              ),
              Icon(Icons.unfold_more_rounded, size: 17, color: p.muted),
            ],
          ),
        ),
      );
    });
  }

  PopupMenuItem<ThemeMode> _item(
    ThemeMode mode,
    String label,
    ThemeMode active,
    AppPalette p,
  ) {
    return PopupMenuItem<ThemeMode>(
      value: mode,
      child: Row(
        children: [
          Icon(_modeIcon(mode), size: 18, color: p.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: TextStyle(color: p.ink))),
          if (mode == active) Icon(Icons.check_rounded, size: 17, color: p.badge),
        ],
      ),
    );
  }
}
