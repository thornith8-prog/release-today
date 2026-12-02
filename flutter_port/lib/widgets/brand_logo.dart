import 'package:flutter/material.dart';

/// Reusable Release Today brand emblem using the transparent PNG asset.
///
/// Automatically adapts between light mode (obsidian mark) and dark mode
/// (crisp light mark) without requiring duplicate raster files.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 28,
    this.onAccent = false,
    this.semanticLabel = 'Release Today',
  });

  static const String assetPath = 'assets/icons/brand_logo.png';

  final double size;

  /// Set to true when rendering on top of [AppPalette.accent] background.
  final bool onAccent;

  final String semanticLabel;

  /// Matrix that inverts RGB channels while preserving native alpha transparency.
  static const ColorFilter _invertFilter = ColorFilter.matrix(<double>[
    -1, 0, 0, 0, 244,
    0, -1, 0, 0, 244,
    0, 0, -1, 0, 246,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shouldInvert = onAccent ? !isDark : isDark;

    final image = Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: semanticLabel,
    );

    return SizedBox(
      width: size,
      height: size,
      child: shouldInvert
          ? ColorFiltered(colorFilter: _invertFilter, child: image)
          : image,
    );
  }
}
