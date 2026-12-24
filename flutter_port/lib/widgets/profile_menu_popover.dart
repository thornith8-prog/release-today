import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'editorial_icons.dart';

/// Displays a Gemini-style account menu popover anchored at the bottom-left
/// directly above the sidebar profile button.
Future<void> showProfileMenuPopover({
  required BuildContext context,
  required GlobalKey anchorKey,
  required AppUser user,
  required AppRouteType currentRouteType,
  required String Function(String key, [Map<String, Object>? params]) t,
  required VoidCallback onSelectUserProfile,
  required VoidCallback onSelectMemory,
  required VoidCallback onSelectSetting,
  required VoidCallback onSelectTelegramMiniApp,
  required VoidCallback onSignOut,
}) {
  final screenSize = MediaQuery.of(context).size;
  Rect? anchorRect;
  final renderObj = anchorKey.currentContext?.findRenderObject();
  if (renderObj is RenderBox && renderObj.hasSize) {
    final topLeft = renderObj.localToGlobal(Offset.zero);
    anchorRect = topLeft & renderObj.size;
  }

  final isRailAnchor = anchorRect != null && anchorRect.width < 120;
  final desiredWidth = isRailAnchor
      ? 256.0.clamp(220.0, screenSize.width - anchorRect.right - 22.0)
      : anchorRect != null
          ? (anchorRect.width + 12).clamp(248.0, screenSize.width - 24.0)
          : 264.0;
  final left = isRailAnchor
      ? (anchorRect.right + 10.0)
          .clamp(12.0, (screenSize.width - desiredWidth - 12.0).clamp(12.0, double.infinity))
      : anchorRect != null
          ? (anchorRect.left - 4.0)
              .clamp(12.0, (screenSize.width - desiredWidth - 12.0).clamp(12.0, double.infinity))
          : 12.0;
  final bottom = isRailAnchor
      ? (screenSize.height - anchorRect.bottom)
          .clamp(12.0, (screenSize.height - 300.0).clamp(12.0, double.infinity))
      : anchorRect != null
          ? (screenSize.height - anchorRect.top + 8.0)
              .clamp(12.0, (screenSize.height - 300.0).clamp(12.0, double.infinity))
          : 72.0;

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: t('profile_menu_label'),
    barrierColor: Colors.black.withAlpha(38),
    transitionDuration: const Duration(milliseconds: 170),
    pageBuilder: (dialogCtx, _, __) {
      return Stack(
        children: [
          Positioned(
            left: left,
            bottom: bottom,
            width: desiredWidth,
            child: Material(
              color: Colors.transparent,
              child: _ProfileMenuCard(
                user: user,
                currentRouteType: currentRouteType,
                t: t,
                onSelectUserProfile: () {
                  Navigator.of(dialogCtx).pop();
                  onSelectUserProfile();
                },
                onSelectMemory: () {
                  Navigator.of(dialogCtx).pop();
                  onSelectMemory();
                },
                onSelectSetting: () {
                  Navigator.of(dialogCtx).pop();
                  onSelectSetting();
                },
                onSelectTelegramMiniApp: () {
                  Navigator.of(dialogCtx).pop();
                  onSelectTelegramMiniApp();
                },
                onSignOut: () {
                  Navigator.of(dialogCtx).pop();
                  onSignOut();
                },
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: isRailAnchor
                ? const Offset(-0.04, 0.02)
                : const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _ProfileMenuCard extends StatelessWidget {
  const _ProfileMenuCard({
    required this.user,
    required this.currentRouteType,
    required this.t,
    required this.onSelectUserProfile,
    required this.onSelectMemory,
    required this.onSelectSetting,
    required this.onSelectTelegramMiniApp,
    required this.onSignOut,
  });

  final AppUser user;
  final AppRouteType currentRouteType;
  final String Function(String key, [Map<String, Object>? params]) t;
  final VoidCallback onSelectUserProfile;
  final VoidCallback onSelectMemory;
  final VoidCallback onSelectSetting;
  final VoidCallback onSelectTelegramMiniApp;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkMode;
    final initial =
        user.name.trim().isNotEmpty ? user.name.trim()[0].toUpperCase() : 'U';

    final isMemory = currentRouteType == AppRouteType.memory;
    final isSettings = currentRouteType == AppRouteType.settings;
    final isTelegram = currentRouteType == AppRouteType.telegram;

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 148 : 42),
            blurRadius: isDark ? 40 : 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Compact Gemini-style account header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Row(
              children: [
                if (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                  ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: user.avatarUrl!,
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      memCacheWidth: 72,
                      memCacheHeight: 72,
                      errorWidget: (_, __, ___) =>
                          _initialAvatar(initial, c.avatar),
                    ),
                  )
                else
                  _initialAvatar(initial, c.avatar),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      if (user.email != null && user.email!.isNotEmpty)
                        Text(
                          user.email!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Primary menu items: User profile, Memory, Setting
          Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ProfileMenuItem(
                  icon: Icons.person_outline_rounded,
                  label: t('profile_menu_user_profile'),
                  active: false,
                  onTap: onSelectUserProfile,
                ),
                const SizedBox(height: 2),
                _ProfileMenuItem(
                  iconWidget: MemoryNodesIcon(
                    size: 19,
                    active: isMemory,
                    color: isMemory ? c.accent : c.muted,
                  ),
                  label: t('profile_menu_memory'),
                  active: isMemory,
                  onTap: onSelectMemory,
                ),
                const SizedBox(height: 2),
                _ProfileMenuItem(
                  icon: Icons.settings_outlined,
                  label: t('profile_menu_setting'),
                  active: isSettings,
                  onTap: onSelectSetting,
                ),
                const SizedBox(height: 2),
                _ProfileMenuItem(
                  iconWidget: TelegramMiniAppIcon(
                    size: 19,
                    active: isTelegram,
                    color: isTelegram ? c.accent : c.muted,
                  ),
                  label: t('telegram_mini_app'),
                  active: isTelegram,
                  onTap: onSelectTelegramMiniApp,
                ),
              ],
            ),
          ),

          // Sign out footer
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: _ProfileMenuItem(
              iconWidget: SignOutIcon(
                size: 19,
                color: c.danger,
              ),
              label: t('sign_out'),
              active: false,
              danger: true,
              onTap: onSignOut,
            ),
          ),
        ],
      ),
    );
  }

  Widget _initialAvatar(String initial, Color bg) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _ProfileMenuItem extends StatelessWidget {
  const _ProfileMenuItem({
    this.icon,
    this.iconWidget,
    required this.label,
    required this.active,
    required this.onTap,
    this.danger = false,
  }) : assert(icon != null || iconWidget != null);

  final IconData? icon;
  final Widget? iconWidget;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = danger
        ? c.danger
        : active
            ? c.ink
            : c.ink.withAlpha(230);
    final iconColor = danger
        ? c.danger
        : active
            ? c.accent
            : c.muted;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      hoverColor: danger ? c.danger.withAlpha(22) : c.field,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? c.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            iconWidget ?? Icon(icon!, size: 19, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
