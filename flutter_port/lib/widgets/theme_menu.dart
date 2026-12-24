import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/storage.dart';
import '../state/app_state.dart';
import 'christmas_decor.dart';
import 'editorial_icons.dart';

class ThemeMenuTile extends StatelessWidget {
  const ThemeMenuTile({super.key, this.collapsed = false});

  final bool collapsed;

  Widget _buildIcon(
    ThemePreference pref, {
    required double size,
    required Color color,
    bool active = false,
  }) {
    switch (pref) {
      case ThemePreference.light:
        return ThemeSunIcon(size: size, color: color, active: active);
      case ThemePreference.dark:
        return ThemeMoonIcon(size: size, color: color, active: active);
      case ThemePreference.system:
        return ThemeSystemIcon(size: size, color: color, active: active);
    }
  }

  String _labelFor(AppState state, ThemePreference pref) {
    switch (pref) {
      case ThemePreference.light:
        return state.t('theme_light');
      case ThemePreference.dark:
        return state.t('theme_dark');
      case ThemePreference.system:
        return state.t('theme_system');
    }
  }

  void _openCollapsedMenu(BuildContext context, AppState state) {
    final box = context.findRenderObject() as RenderBox?;
    final screen = MediaQuery.of(context).size;
    final topLeft = box != null ? box.localToGlobal(Offset.zero) : Offset.zero;
    final size = box?.size ?? const Size(40, 40);
    final left = (topLeft.dx + size.width + 10.0)
        .clamp(12.0, (screen.width - 232.0).clamp(12.0, double.infinity));
    final bottom = (screen.height - (topLeft.dy + size.height))
        .clamp(12.0, (screen.height - 220.0).clamp(12.0, double.infinity));

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: state.t('appearance'),
      barrierColor: Colors.black.withAlpha(28),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (dialogCtx, _, __) {
        final dc = dialogCtx.colors;
        final dState = dialogCtx.appState;
        final activePref = dState.themePreference;
        return Stack(
          children: [
            Positioned(
              left: left,
              bottom: bottom,
              width: 220,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: dc.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: dc.line),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(46),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...ThemePreference.values.map((pref) {
                        final selected = pref == activePref;
                        return InkWell(
                          onTap: () {
                            dState.setThemePreference(pref);
                            Navigator.of(dialogCtx).pop();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                _buildIcon(
                                  pref,
                                  size: 18,
                                  color: selected ? dc.accent : dc.muted,
                                  active: selected,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _labelFor(dState, pref),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: dc.ink,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: dc.badge,
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                      Divider(color: dc.line, height: 10),
                      InkWell(
                        onTap: () =>
                            dState.setChristmasTheme(!dState.christmasTheme),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              const ChristmasHollyMark(size: 16),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  dState.t('christmas_theme_short'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: dc.ink,
                                  ),
                                ),
                              ),
                              Text(
                                dState.christmasTheme
                                    ? dState.t('christmas_theme_on')
                                    : dState.t('christmas_theme_off'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: dState.christmasTheme
                                      ? dc.badge
                                      : dc.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: const Cubic(0.2, 0, 0, 1),
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(-0.04, 0.02),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final current = state.themePreference;

    if (collapsed) {
      return Center(
        child: Tooltip(
          message: state.t('appearance'),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => _openCollapsedMenu(context, state),
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              child: _buildIcon(current, size: 20, color: c.muted, active: false),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildIcon(current, size: 15, color: c.muted),
              const SizedBox(width: 6),
              Text(
                state.t('appearance'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: ThemePreference.values.map((pref) {
              final selected = pref == current;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: pref != ThemePreference.dark ? 4 : 0,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => state.setThemePreference(pref),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: selected ? c.card : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: selected
                            ? Border.all(color: c.line)
                            : Border.all(color: Colors.transparent),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildIcon(
                            pref,
                            size: 15,
                            color: selected ? c.accent : c.muted,
                            active: selected,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _labelFor(state, pref),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected ? c.ink : c.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => state.setChristmasTheme(!state.christmasTheme),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Row(
                  children: [
                    const ChristmasHollyMark(size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        state.t('christmas_theme_short'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: c.ink,
                        ),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 34,
                      height: 19,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: state.christmasTheme ? c.accent : c.card,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: state.christmasTheme ? c.accent : c.line,
                        ),
                      ),
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 160),
                        alignment: state.christmasTheme
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            color: state.christmasTheme ? Colors.white : c.muted,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
