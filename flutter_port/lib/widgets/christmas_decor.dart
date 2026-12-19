import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';

class _SnowflakeSpec {
  const _SnowflakeSpec({
    required this.xFraction,
    required this.diameter,
    required this.durationSec,
    required this.phaseOffset,
  });

  final double xFraction;
  final double diameter;
  final double durationSec;
  final double phaseOffset;
}

const List<_SnowflakeSpec> _snowflakes = [
  _SnowflakeSpec(xFraction: 0.06, diameter: 5, durationSec: 13.0, phaseOffset: 2.0 / 13.0),
  _SnowflakeSpec(xFraction: 0.14, diameter: 7, durationSec: 16.0, phaseOffset: 7.0 / 16.0),
  _SnowflakeSpec(xFraction: 0.23, diameter: 4, durationSec: 11.0, phaseOffset: 4.0 / 11.0),
  _SnowflakeSpec(xFraction: 0.32, diameter: 6, durationSec: 15.0, phaseOffset: 10.0 / 15.0),
  _SnowflakeSpec(xFraction: 0.41, diameter: 5, durationSec: 12.0, phaseOffset: 1.0 / 12.0),
  _SnowflakeSpec(xFraction: 0.49, diameter: 7, durationSec: 17.0, phaseOffset: 9.0 / 17.0),
  _SnowflakeSpec(xFraction: 0.58, diameter: 4, durationSec: 14.0, phaseOffset: 5.0 / 14.0),
  _SnowflakeSpec(xFraction: 0.66, diameter: 6, durationSec: 13.5, phaseOffset: 11.0 / 13.5),
  _SnowflakeSpec(xFraction: 0.74, diameter: 5, durationSec: 16.5, phaseOffset: 3.0 / 16.5),
  _SnowflakeSpec(xFraction: 0.82, diameter: 7, durationSec: 14.5, phaseOffset: 8.0 / 14.5),
  _SnowflakeSpec(xFraction: 0.90, diameter: 4, durationSec: 12.5, phaseOffset: 6.0 / 12.5),
  _SnowflakeSpec(xFraction: 0.96, diameter: 6, durationSec: 15.5, phaseOffset: 12.0 / 15.5),
];

/// Subtle ambient snowfall overlay that never intercepts pointer events
/// and automatically disables when reduced-motion is active.
class ChristmasSnowOverlay extends StatefulWidget {
  const ChristmasSnowOverlay({super.key});

  @override
  State<ChristmasSnowOverlay> createState() => _ChristmasSnowOverlayState();
}

class _ChristmasSnowOverlayState extends State<ChristmasSnowOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    final c = context.colors;
    final isDark = context.isDarkMode;

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _SnowOverlayPainter(
                elapsedSec: _controller.value * 60.0,
                isDark: isDark,
                inkColor: c.ink,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _SnowOverlayPainter extends CustomPainter {
  _SnowOverlayPainter({
    required this.elapsedSec,
    required this.isDark,
    required this.inkColor,
  });

  final double elapsedSec;
  final bool isDark;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final baseColor = isDark
        ? const Color(0xB8FFFFFF)
        : Color.lerp(Colors.white, inkColor, 0.26)!;

    for (final flake in _snowflakes) {
      final rawProgress =
          (elapsedSec / flake.durationSec + flake.phaseOffset) % 1.0;

      double opacity;
      if (rawProgress < 0.12) {
        opacity = (rawProgress / 0.12) * 0.7;
      } else if (rawProgress < 0.85) {
        final mid = (rawProgress - 0.12) / (0.85 - 0.12);
        opacity = 0.7 - (mid * 0.15);
      } else {
        opacity = ((1.0 - rawProgress) / 0.15) * 0.55;
      }
      if (opacity <= 0.01) continue;

      final x = flake.xFraction * size.width + (26.0 * rawProgress);
      final y = -16.0 + (size.height + 32.0) * rawProgress;
      final radius = flake.diameter / 2.0;

      final alphaByte = (opacity.clamp(0.0, 1.0) * 255).round();
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            baseColor.withAlpha(alphaByte),
            baseColor.withAlpha(0),
          ],
          stops: const [0.0, 0.74],
        ).createShader(Rect.fromCircle(center: Offset(x, y), radius: radius));

      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowOverlayPainter oldDelegate) {
    return oldDelegate.elapsedSec != elapsedSec ||
        oldDelegate.isDark != isDark ||
        oldDelegate.inkColor != inkColor;
  }
}

/// Subtle warm festive backdrop matching the web `.ai-canvas-backdrop` glows.
class ChristmasCanvasBackdrop extends StatelessWidget {
  const ChristmasCanvasBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _CanvasBackdropPainter(
            accent: c.accent,
            evergreen: c.aiCyan,
            gold: c.xmasGold,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _CanvasBackdropPainter extends CustomPainter {
  _CanvasBackdropPainter({
    required this.accent,
    required this.evergreen,
    required this.gold,
  });

  final Color accent;
  final Color evergreen;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    void drawGlow(Offset center, double radius, Color color, double alpha) {
      final alphaByte = (alpha.clamp(0.0, 1.0) * 255).round();
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withAlpha(alphaByte),
            color.withAlpha(0),
          ],
          stops: const [0.0, 0.72],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final maxDim = math.max(size.width, size.height);
    drawGlow(
      Offset(size.width * 0.22, -size.height * 0.06),
      maxDim * 0.55,
      accent,
      0.09,
    );
    drawGlow(
      Offset(size.width * 0.86, -size.height * 0.04),
      maxDim * 0.44,
      evergreen,
      0.09,
    );
    drawGlow(
      Offset(size.width * 0.50, 0),
      maxDim * 0.30,
      gold,
      0.05,
    );
  }

  @override
  bool shouldRepaint(covariant _CanvasBackdropPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.evergreen != evergreen ||
        oldDelegate.gold != gold;
  }
}

/// Thin festive gradient rule along the top navigation bar.
class ChristmasGarlandLine extends StatelessWidget {
  const ChristmasGarlandLine({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IgnorePointer(
      child: Container(
        height: 2,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.transparent,
              c.aiCyan.withAlpha(158),
              c.xmasGold.withAlpha(178),
              c.accent.withAlpha(173),
              Colors.transparent,
            ],
            stops: const [0.0, 0.20, 0.50, 0.80, 1.0],
          ),
        ),
      ),
    );
  }
}

/// Crisp holly leaf and berry mark matching `ChristmasHollyMark` on web.
class ChristmasHollyMark extends StatelessWidget {
  const ChristmasHollyMark({
    super.key,
    this.size = 16,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HollyMarkPainter(isDark: context.isDarkMode),
      ),
    );
  }
}

class _HollyMarkPainter extends CustomPainter {
  _HollyMarkPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    canvas.save();
    canvas.scale(sx, sy);

    // Top-left holly leaf
    final leaf1 = Path()
      ..moveTo(12.2, 12.2)
      ..cubicTo(9.5, 11.4, 7.6, 9.3, 7.5, 6.4)
      ..cubicTo(10.3, 6.6, 12.6, 8.4, 13.2, 11.1)
      ..cubicTo(12.9, 11.5, 12.6, 11.9, 12.2, 12.2)
      ..close();
    canvas.drawPath(
      leaf1,
      Paint()..color = isDark ? const Color(0xFF34D399) : const Color(0xFF15803D),
    );

    // Right holly leaf
    final leaf2 = Path()
      ..moveTo(12.8, 12.6)
      ..cubicTo(15.4, 11.7, 18.3, 12.2, 20.2, 14.2)
      ..cubicTo(18.3, 16.2, 15.4, 16.6, 12.9, 15.4)
      ..cubicTo(12.8, 14.5, 12.8, 13.5, 12.8, 12.6)
      ..close();
    canvas.drawPath(
      leaf2,
      Paint()..color = isDark ? const Color(0xFF10B981) : const Color(0xFF166534),
    );

    // Three crimson berries
    canvas.drawCircle(
      const Offset(11.2, 12.6),
      1.8,
      Paint()..color = isDark ? const Color(0xFFEF4444) : const Color(0xFFB91C1C),
    );
    canvas.drawCircle(
      const Offset(13.9, 11.5),
      1.5,
      Paint()..color = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
    );
    canvas.drawCircle(
      const Offset(13.1, 14.3),
      1.45,
      Paint()..color = isDark ? const Color(0xFFEF4444) : const Color(0xFF991B1B),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HollyMarkPainter oldDelegate) {
    return oldDelegate.isDark != isDark;
  }
}
