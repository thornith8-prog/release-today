import 'package:flutter/material.dart';

/// Semantic color palette matching the monochrome Release Today logo.
///
/// Light mode: crisp white canvas (#FFFFFF) with obsidian ink/accent (#0B0B0D / #111114).
/// Dark mode: deep obsidian canvas (#141417 / #0B0B0D) with stark off-white accent (#F4F4F6).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ink,
    required this.muted,
    required this.line,
    required this.field,
    required this.sidebar,
    required this.surface,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.badge,
    required this.avatar,
    required this.danger,
  });

  final Color ink;
  final Color muted;
  final Color line;
  final Color field;
  final Color sidebar;
  final Color surface;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color badge;
  final Color avatar;
  final Color danger;

  static const AppPalette light = AppPalette(
    ink: Color(0xFF0B0B0D),
    muted: Color(0xFF63636B),
    line: Color(0xFFE2E2E6),
    field: Color(0xFFF2F2F4),
    sidebar: Color(0xFFF7F7F8),
    surface: Color(0xFFFFFFFF),
    accent: Color(0xFF111114),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFEBEBEF),
    badge: Color(0xFF18181B),
    avatar: Color(0xFF18181B),
    danger: Color(0xFFDC2626),
  );

  static const AppPalette dark = AppPalette(
    ink: Color(0xFFF4F4F6),
    muted: Color(0xFFA1A1AA),
    line: Color(0xFF2E2E34),
    field: Color(0xFF1E1E22),
    sidebar: Color(0xFF0B0B0D),
    surface: Color(0xFF141417),
    accent: Color(0xFFF4F4F6),
    onAccent: Color(0xFF0B0B0D),
    accentSoft: Color(0xFF222227),
    badge: Color(0xFFF4F4F6),
    avatar: Color(0xFF27272D),
    danger: Color(0xFFF87171),
  );

  @override
  AppPalette copyWith({
    Color? ink,
    Color? muted,
    Color? line,
    Color? field,
    Color? sidebar,
    Color? surface,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? badge,
    Color? avatar,
    Color? danger,
  }) {
    return AppPalette(
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      field: field ?? this.field,
      sidebar: sidebar ?? this.sidebar,
      surface: surface ?? this.surface,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      badge: badge ?? this.badge,
      avatar: avatar ?? this.avatar,
      danger: danger ?? this.danger,
    );
  }

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      field: Color.lerp(field, other.field, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      badge: Color.lerp(badge, other.badge, t)!,
      avatar: Color.lerp(avatar, other.avatar, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppPalette.dark
          : AppPalette.light);
}

class AppTheme {
  static const String fontFamily = 'KantumruyPro';

  static ThemeData light() => _build(Brightness.light, AppPalette.light);

  static ThemeData dark() => _build(Brightness.dark, AppPalette.dark);

  static ThemeData _build(Brightness brightness, AppPalette p) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.badge,
      onSecondary: p.onAccent,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.ink,
      surfaceContainerHighest: p.field,
      outline: p.line,
      outlineVariant: p.line.withValues(alpha: 0.6),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.surface,
      dividerColor: p.line,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.field,
        hintStyle: TextStyle(color: p.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(999),
        thickness: WidgetStateProperty.all(6),
        thumbColor: WidgetStateProperty.all(p.ink.withValues(alpha: 0.2)),
      ),
    );
  }
}
