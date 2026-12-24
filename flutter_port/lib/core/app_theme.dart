import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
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
    required this.xmasGold,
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
  final Color xmasGold;
  final Color onAccent;
  final Color accentSoft;
  final Color badge;
  final Color avatar;
  final Color danger;

  static const AppColors light = AppColors(
    ink: Color(0xFF171D1A),
    muted: Color(0xFF55615C),
    line: Color(0xFFE2DCD3),
    field: Color(0xFFF2EEE7),
    sidebar: Color(0xFFF6F3EC),
    surface: Color(0xFFFCFBF8),
    card: Color(0xFFFFFFFF),
    accent: Color(0xFFB91C1C),
    aiCyan: Color(0xFF15803D),
    xmasGold: Color(0xFFB45309),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFFDECEC),
    badge: Color(0xFF166534),
    avatar: Color(0xFF7F1D1D),
    danger: Color(0xFFDC2626),
  );

  static const AppColors dark = AppColors(
    ink: Color(0xFFF4F5F0),
    muted: Color(0xFFA1ABA5),
    line: Color(0xFF203129),
    field: Color(0xFF12201A),
    sidebar: Color(0xFF070E0B),
    surface: Color(0xFF0A1410),
    card: Color(0xFF0F1D17),
    accent: Color(0xFFDC2626),
    aiCyan: Color(0xFF34D399),
    xmasGold: Color(0xFFFBBF24),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFF2A1619),
    badge: Color(0xFF6EE7B7),
    avatar: Color(0xFF7F1D1D),
    danger: Color(0xFFF87171),
  );

  static const AppColors lightStandard = AppColors(
    ink: Color(0xFF0F172A),
    muted: Color(0xFF5B6472),
    line: Color(0xFFE2E8F0),
    field: Color(0xFFF1F5F9),
    sidebar: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    accent: Color(0xFF1D4ED8),
    aiCyan: Color(0xFF0891B2),
    xmasGold: Color(0xFF0284C7),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFEFF6FF),
    badge: Color(0xFF1E40AF),
    avatar: Color(0xFF1E3A8A),
    danger: Color(0xFFDC2626),
  );

  static const AppColors darkStandard = AppColors(
    ink: Color(0xFFF1F5F9),
    muted: Color(0xFF94A3B8),
    line: Color(0xFF1E293B),
    field: Color(0xFF162033),
    sidebar: Color(0xFF090E1A),
    surface: Color(0xFF0B1220),
    card: Color(0xFF111A2E),
    accent: Color(0xFF3B82F6),
    aiCyan: Color(0xFF22D3EE),
    xmasGold: Color(0xFF38BDF8),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFF172554),
    badge: Color(0xFF93C5FD),
    avatar: Color(0xFF1E3A8A),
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
    Color? xmasGold,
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
      xmasGold: xmasGold ?? this.xmasGold,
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
      xmasGold: Color.lerp(xmasGold, other.xmasGold, t)!,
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

  /// Cross-platform UI fallback stack for symbols, emojis, and non-Latin glyphs
  /// across Android, iOS, macOS, Windows, Linux, and Web.
  static const List<String> fontFamilyFallback = <String>[
    'Inter',
    'SF Pro Text',
    'Segoe UI',
    'Roboto',
    'Noto Sans',
    'Noto Sans Khmer',
    'Apple Color Emoji',
    'Segoe UI Emoji',
    'Noto Color Emoji',
    'sans-serif',
  ];

  /// Platform-appropriate monospace font so Apple (iOS/macOS) and Windows
  /// render code/IDs cleanly instead of falling back to proportional sans-serif.
  static String get monoFontFamily {
    if (kIsWeb) return 'monospace';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return 'Menlo';
      case TargetPlatform.windows:
        return 'Consolas';
      case TargetPlatform.android:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return 'monospace';
    }
  }

  static const List<String> monoFontFamilyFallback = <String>[
    'SF Mono',
    'Menlo',
    'Consolas',
    'DejaVu Sans Mono',
    'Roboto Mono',
    'Courier New',
    'monospace',
  ];

  static ThemeData light({bool christmas = true}) =>
      _build(Brightness.light, christmas ? AppColors.light : AppColors.lightStandard);

  static ThemeData dark({bool christmas = true}) =>
      _build(Brightness.dark, christmas ? AppColors.dark : AppColors.darkStandard);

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

    final baseTextTheme = ThemeData(brightness: brightness).textTheme.apply(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          bodyColor: c.ink,
          displayColor: c.ink,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      // Keep identical spacing/sizing across mobile, tablet, macOS, Windows, Linux, and Web
      // (overrides Flutter's compact default on desktop platforms).
      visualDensity: VisualDensity.standard,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.surface,
      canvasColor: c.surface,
      cardColor: c.card,
      dividerColor: c.line,
      extensions: <ThemeExtension<dynamic>>[c],
      textTheme: baseTextTheme,
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.line),
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: c.ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          fontSize: 13.5,
          color: c.muted,
          height: 1.45,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.line),
        ),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          fontSize: 13.5,
          color: c.ink,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: c.surface,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.ink,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: c.surface,
        ),
        waitDuration: const Duration(milliseconds: 350),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          side: BorderSide(color: c.line),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        interactive: true,
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(999),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.dragged)) {
            return c.accent.withAlpha(110);
          }
          return c.ink.withAlpha(51);
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.field,
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: c.muted,
          fontSize: 14,
        ),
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
