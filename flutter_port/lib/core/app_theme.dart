import 'package:flutter/material.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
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

  static const AppColors light = AppColors(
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

  static const AppColors dark = AppColors(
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
  AppColors copyWith({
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
    return AppColors(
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
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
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

extension AppColorsContext on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  AppTheme._();

  static const String fontFamily = 'KantumruyPro';

  static ThemeData light() => _build(Brightness.light, AppColors.light);

  static ThemeData dark() => _build(Brightness.dark, AppColors.dark);

  static ThemeData _build(Brightness brightness, AppColors c) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.badge,
      onSecondary: c.onAccent,
      error: c.danger,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.surface,
      dividerColor: c.line,
      extensions: <ThemeExtension<dynamic>>[c],
      textTheme: ThemeData(brightness: brightness)
          .textTheme
          .apply(
            fontFamily: fontFamily,
            bodyColor: c.ink,
            displayColor: c.ink,
          ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(999),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered)) {
            return c.ink.withAlpha(82);
          }
          return c.ink.withAlpha(51);
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.field,
        hintStyle: TextStyle(color: c.muted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.accent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.danger, width: 1.4),
        ),
      ),
    );
  }
}
