import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/translations.dart';
import '../state/app_state.dart';
import 'christmas_decor.dart';
import 'editorial_icons.dart';
import 'pill_button.dart';

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.isWide,
  });

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final user = state.user;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompactCover = screenWidth < 380;
    final hGap = isCompactCover ? 6.0 : 8.0;

    return Stack(
      children: [
        Container(
          height: 58,
          padding: EdgeInsets.symmetric(
            horizontal: isWide
                ? 20
                : isCompactCover
                    ? 8
                    : 12,
          ),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
          // Drawer toggle button (mobile / tablet only; logo & brand live solely inside the sidebar)
          if (!isWide)
            Tooltip(
              message: state.t('menu'),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => state.setMobileDrawerOpen(!state.mobileDrawerOpen),
                child: Container(
                  width: isCompactCover ? 34 : 38,
                  height: isCompactCover ? 34 : 38,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.menu_rounded,
                    size: isCompactCover ? 20 : 21,
                    color: c.ink,
                  ),
                ),
              ),
            ),

          const Spacer(),

          // Language toggle (EN / KM)
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: c.field,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LangPill(
                  label: state.t('en'),
                  active: state.language == LanguageCode.en,
                  onTap: () => state.setLanguage(LanguageCode.en),
                ),
                _LangPill(
                  label: state.t('km'),
                  active: state.language == LanguageCode.km,
                  onTap: () => state.setLanguage(LanguageCode.km),
                ),
              ],
            ),
          ),

          SizedBox(width: hGap),

          // Contact Us quick button
          if (isWide)
            PillButton(
              label: state.t('contact_us'),
              iconWidget: ContactDispatchIcon(size: 15, color: c.ink),
              variant: PillButtonVariant.outlined,
              compact: true,
              onPressed: state.openContactDialog,
            )
          else
            Tooltip(
              message: state.t('contact_us'),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: state.openContactDialog,
                child: Container(
                  width: isCompactCover ? 32 : 34,
                  height: isCompactCover ? 32 : 34,
                  decoration: BoxDecoration(
                    color: c.field,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.line),
                  ),
                  alignment: Alignment.center,
                  child: ContactDispatchIcon(size: 16, color: c.ink),
                ),
              ),
            ),

          SizedBox(width: hGap),

          // Auth actions or Profile Chip
          if (user == null) ...[
            PillButton(
              label: state.t('sign_in'),
              variant: PillButtonVariant.outlined,
              compact: true,
              onPressed: () => state.openAuthDialog(mode: AuthDialogMode.signIn),
            ),
            if (isWide) ...[
              const SizedBox(width: 8),
              PillButton(
                label: state.t('sign_up'),
                variant: PillButtonVariant.primary,
                compact: true,
                onPressed: () =>
                    state.openAuthDialog(mode: AuthDialogMode.signUp),
              ),
            ],
          ] else ...[
            Tooltip(
              message: state.t('profile_open'),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: state.openProfileDialog,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _UserAvatar(
                        name: user.name,
                        avatarUrl: user.avatarUrl,
                        size: 26,
                      ),
                      if (isWide) ...[
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 120),
                          child: Text(
                            user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
        ),
        if (state.christmasTheme)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ChristmasGarlandLine(),
          ),
      ],
    );
  }
}

class _LangPill extends StatelessWidget {
  const _LangPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? c.card : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? c.badge : c.muted,
          ),
        ),
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({
    required this.name,
    required this.avatarUrl,
    required this.size,
  });

  final String name;
  final String? avatarUrl;
  final double size;

  String get _initial {
    final clean = name.trim();
    return clean.isNotEmpty ? clean[0].toUpperCase() : 'U';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: avatarUrl!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          memCacheWidth: (size * 2).round(),
          memCacheHeight: (size * 2).round(),
          errorWidget: (_, __, ___) => _FallbackCircle(
            initial: _initial,
            size: size,
            bg: c.avatar,
          ),
        ),
      );
    }
    return _FallbackCircle(initial: _initial, size: size, bg: c.avatar);
  }
}

class _FallbackCircle extends StatelessWidget {
  const _FallbackCircle({
    required this.initial,
    required this.size,
    required this.bg,
  });

  final String initial;
  final double size;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.48,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
