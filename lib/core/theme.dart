import 'package:flutter/material.dart';

/// Semantic color tokens for the whole app, in the style of modern AI chat
/// products: neutral surfaces, near-black text, one teal-green accent.
///
/// Access with `context.colors.ink` etc. — never hardcode colors in widgets,
/// so light and dark mode both stay correct.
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

  /// Primary text.
  final Color ink;

  /// Secondary text (captions, hints). ≥4.5:1 on [surface] and [sidebar].
  final Color muted;

  /// Hairline borders and dividers.
  final Color line;

  /// Input/composer fill and hover surfaces.
  final Color field;

  /// Sidebar / drawer background.
  final Color sidebar;

  /// Card and dialog background.
  final Color surface;

  /// Brand accent fill (icons, progress, send button).
  final Color accent;

  /// Text/icons drawn on top of [accent].
  final Color onAccent;

  /// Tinted accent background (selected chips, user bubble).
  final Color accentSoft;

  /// Text-safe accent (links, badges, small labels). ≥4.5:1 on [surface].
  final Color badge;

  /// User avatar / identity color.
  final Color avatar;

  /// Errors and destructive actions.
  final Color danger;

  static const light = AppColors(
    ink: Color(0xFF0D0D0D),
    muted: Color(0xFF6E6E80),
    line: Color(0xFFE5E5E5),
    field: Color(0xFFF4F4F4),
    sidebar: Color(0xFFF9F9F9),
    surface: Color(0xFFFFFFFF),
    accent: Color(0xFF10A37F),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE7F5F0),
    badge: Color(0xFF0B7A5E),
    avatar: Color(0xFFF0486B),
    danger: Color(0xFFDC2626),
  );

  static const dark = AppColors(
    ink: Color(0xFFECECEC),
    muted: Color(0xFFB4B4B4),
    line: Color(0xFF424242),
    field: Color(0xFF2F2F2F),
    sidebar: Color(0xFF171717),
    surface: Color(0xFF212121),
    accent: Color(0xFF19C37D),
    onAccent: Color(0xFF0D0D0D),
    accentSoft: Color(0xFF12352B),
    badge: Color(0xFF19C37D),
    avatar: Color(0xFFF0486B),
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

/// Shorthand for reading the semantic palette: `context.colors.ink`.
extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

ThemeData buildTheme() => _build(Brightness.light);

ThemeData buildDarkTheme() => _build(Brightness.dark);

ThemeData _build(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.badge,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.danger,
    onError: brightness == Brightness.light ? Colors.white : c.surface,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.muted,
    outline: c.line,
    outlineVariant: c.line,
    surfaceContainerHighest: c.field,
    surfaceContainerHigh: c.field,
    surfaceContainer: c.sidebar,
    surfaceContainerLow: c.sidebar,
    surfaceContainerLowest: c.surface,
  );

  // KantumruyPro covers Khmer and Latin, so both scripts render in one
  // consistent family (bundled in fonts/, registered in pubspec.yaml).
  const fontFamily = 'KantumruyPro';
  final baseText = (brightness == Brightness.light
          ? Typography.blackMountainView
          : Typography.whiteMountainView)
      .apply(fontFamily: fontFamily, bodyColor: c.ink, displayColor: c.ink);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [c],
    scaffoldBackgroundColor: c.surface,
    dividerColor: c.line,
    fontFamily: fontFamily,
    textTheme: baseText,
    splashFactory: InkRipple.splashFactory,
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.field,
      hintStyle: TextStyle(color: c.muted),
      labelStyle: TextStyle(color: c.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.danger, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.muted,
      textColor: c.ink,
      selectedColor: c.ink,
      selectedTileColor: c.ink.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.badge),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.badge,
        foregroundColor: c.onAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        side: BorderSide(color: c.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: c.muted),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      linearTrackColor: c.field,
      circularTrackColor: c.field,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: brightness == Brightness.light ? c.ink : c.field,
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: brightness == Brightness.light ? c.surface : c.ink,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: brightness == Brightness.light ? c.ink : c.field,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        color: brightness == Brightness.light ? c.surface : c.ink,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.line),
      ),
      textStyle: TextStyle(fontFamily: fontFamily, color: c.ink),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.field,
      selectedColor: c.accentSoft,
      labelStyle: TextStyle(fontFamily: fontFamily, color: c.ink),
      side: BorderSide(color: c.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(c.ink.withValues(alpha: 0.2)),
    ),
  );
}
