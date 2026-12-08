import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Renders the Release Today logo with dark-mode color inversion and 1.27x visual crop
/// matching React's `BrandLogo.tsx`.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 32,
  });

  final double size;

  static const ColorFilter _invertFilter = ColorFilter.matrix(<double>[
    -1, 0, 0, 0, 255,
    0, -1, 0, 0, 255,
    0, 0, -1, 0, 255,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    Widget image = Image.asset(
      'assets/images/brand_logo.png',
      width: size,
      height: size,
      cacheWidth: (size * 3).round(),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => Icon(
        Icons.newspaper_rounded,
        size: size * 0.72,
        color: context.colors.ink,
      ),
    );

    if (isDark) {
      image = ColorFiltered(
        colorFilter: _invertFilter,
        child: image,
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: ClipRect(
        child: Transform.scale(
          scale: 1.27,
          child: image,
        ),
      ),
    );
  }
}
