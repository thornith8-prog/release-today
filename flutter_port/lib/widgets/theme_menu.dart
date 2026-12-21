import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/storage.dart';
import '../state/app_state.dart';
import 'christmas_decor.dart';

class ThemeMenuTile extends StatelessWidget {
  const ThemeMenuTile({super.key});

  IconData _iconFor(ThemePreference pref) {
    switch (pref) {
      case ThemePreference.light:
        return Icons.light_mode_outlined;
      case ThemePreference.dark:
        return Icons.dark_mode_outlined;
      case ThemePreference.system:
        return Icons.contrast_rounded;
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final current = state.themePreference;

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
              Icon(_iconFor(current), size: 15, color: c.muted),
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
                          Icon(
                            _iconFor(pref),
                            size: 14,
                            color: selected ? c.accent : c.muted,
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
