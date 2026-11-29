import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../core/theme.dart';
import '../../widgets/auth_dialog.dart';
import '../../widgets/pill_button.dart';

class TopBar extends GetView<AppController> {
  const TopBar({super.key, required this.onMenu, required this.wide});

  final VoidCallback onMenu;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 8, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: wide ? 'toggle_sidebar'.tr : 'menu'.tr,
            icon: Icon(wide ? Icons.view_sidebar_outlined : Icons.menu),
            onPressed: onMenu,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Obx(() {
                if (controller.user.value != null) {
                  return Row(
                    spacing: 10,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _LanguageSwitch(),
                      PillButton(
                          label: 'contact_us'.tr,
                          onPressed: controller.contactUs)
                    ],
                  );
                }
                return Row(
                  spacing: 10,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _LanguageSwitch(),
                    PillButton(
                      label: 'sign_in'.tr,
                      onPressed: () => showAuthDialog(
                        context,
                        initialMode: AuthDialogMode.signIn,
                      ),
                    ),
                    PillButton(
                      label: 'sign_up'.tr,
                      filled: true,
                      onPressed: () => showAuthDialog(
                        context,
                        initialMode: AuthDialogMode.signUp,
                      ),
                    ),
                    PillButton(
                        label: 'contact_us'.tr, onPressed: controller.contactUs)
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

/// Khmer / English dropdown select rendered immediately to the left of the
/// sign-in buttons. Choosing a language updates both `AppController.languageCode`
/// and the active GetX locale so every label re-renders in the chosen language.
class _LanguageSwitch extends GetView<AppController> {
  const _LanguageSwitch();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Obx(() {
      final code = controller.languageCode.value;
      return DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: code,
          items: const [
            DropdownMenuItem(value: 'km', child: Text('KM')),
            DropdownMenuItem(value: 'en', child: Text('EN')),
          ],
          onChanged: (next) {
            if (next == null) return;
            controller.setLanguage(next);
          },
          style: textTheme.labelSmall?.copyWith(color: context.colors.ink),
          iconEnabledColor: context.colors.ink,
          dropdownColor: context.colors.surface,
          borderRadius: BorderRadius.circular(8),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
      );
    });
  }
}
