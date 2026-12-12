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
    required this.card,
    required this.accent,
    required this.aiCyan,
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
  final Color card;
  final Color accent;
  final Color aiCyan;
  final Color onAccent;
  final Color accentSoft;
  final Color badge;
  final Color avatar;
  final Color danger;

  static const AppColors light = AppColors(
    ink: Color(0xFF0F172A),
    muted: Color(0xFF5B657E),
    line: Color(0xFFDCE3F0),
    field: Color(0xFFEBF0F8),
    sidebar: Color(0xFFF1F4FA),
    surface: Color(0xFFF8FAFD),
    card: Color(0xFFFFFFFF),
    accent: Color(0xFF4F46E5),
    aiCyan: Color(0xFF0284C7),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE8ECFE),
    badge: Color(0xFF3730A3),
    avatar: Color(0xFF1E1B4B),
    danger: Color(0xFFDC2626),
  );

  static const AppColors dark = AppColors(
    ink: Color(0xFFF1F5F9),
    muted: Color(0xFF94A3B8),
    line: Color(0xFF222B3E),
    field: Color(0xFF151C2B),
    sidebar: Color(0xFF06090F),
    surface: Color(0xFF0A0E16),
    card: Color(0xFF101623),
    accent: Color(0xFF818CF8),
    aiCyan: Color(0xFF38BDF8),
    onAccent: Color(0xFF0A0E16),
    accentSoft: Color(0xFF1B2340),
    badge: Color(0xFFA5B4FC),
    avatar: Color(0xFF1E2542),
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
    Color? card,
    Color? accent,
    Color? aiCyan,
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
      card: card ?? this.card,
      accent: accent ?? this.accent,
      aiCyan: aiCyan ?? this.aiCyan,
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
      card: Color.lerp(card, other.card, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      aiCyan: Color.lerp(aiCyan, other.aiCyan, t)!,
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
      secondary: c.aiCyan,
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
            return c.accent.withAlpha(110);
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
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.danger, width: 1.5),
        ),
      ),
    );
  }
}
