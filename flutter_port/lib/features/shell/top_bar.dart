import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../core/theme.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/pill_button.dart';

/// Top bar matching React's monochrome BrandLogo lockup, language switcher,
/// and responsive auth/contact action buttons.
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.wide,
    required this.onMenu,
    required this.onGoHome,
    required this.onOpenAuth,
    required this.onOpenContact,
  });

  final bool wide;
  final VoidCallback onMenu;
  final VoidCallback onGoHome;
  final ValueChanged<String> onOpenAuth;
  final VoidCallback onOpenContact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final app = Get.find<AppController>();
    final showContactPill = MediaQuery.sizeOf(context).width >= 768;

    return Container(
      height: 56,
      padding: EdgeInsets.symmetric(horizontal: wide ? 20 : 10),
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: 0.96),
        border: Border(
          bottom: BorderSide(color: p.line.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onMenu,
            tooltip: wide ? 'toggle_sidebar'.tr : 'menu'.tr,
            icon: Icon(
              wide ? Icons.view_sidebar_outlined : Icons.menu_rounded,
              size: 21,
              color: p.ink,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: InkWell(
              onTap: onGoHome,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BrandLogo(size: 28),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'app_name'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          Obx(() {
            final lang = app.languageCode.value;
            return DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: lang,
                dropdownColor: p.surface,
                borderRadius: BorderRadius.circular(10),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: p.ink,
                ),
                items: const [
                  DropdownMenuItem(value: 'km', child: Text('KM')),
                  DropdownMenuItem(value: 'en', child: Text('EN')),
                ],
                onChanged: (v) {
                  if (v != null) app.setLanguage(v);
                },
              ),
            );
          }),
          const SizedBox(width: 8),
          Obx(() {
            if (app.user.value != null) return const SizedBox.shrink();
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PillButton(
                  label: 'sign_in'.tr,
                  onTap: () => onOpenAuth('signIn'),
                ),
                const SizedBox(width: 6),
                PillButton(
                  label: 'sign_up'.tr,
                  filled: true,
                  onTap: () => onOpenAuth('signUp'),
                ),
                const SizedBox(width: 6),
              ],
            );
          }),
          if (showContactPill)
            PillButton(label: 'contact_us'.tr, onTap: onOpenContact)
          else
            IconButton(
              onPressed: onOpenContact,
              tooltip: 'contact_us'.tr,
              style: IconButton.styleFrom(
                side: BorderSide(color: p.line),
                fixedSize: const Size(36, 36),
              ),
              icon: Icon(Icons.mail_outline_rounded, size: 17, color: p.ink),
            ),
        ],
      ),
    );
  }
}
