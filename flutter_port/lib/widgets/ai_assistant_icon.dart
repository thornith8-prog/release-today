import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Custom animated AI assistant emblem matching the web `AiAssistantIcon` SVG:
/// - Slowly rotating dashed orbital ring with orbiting node dot (7.5s)
/// - Breathing central 4-point AI star core (2.8s)
/// - Twinkling upper-right secondary spark (2.4s)
class AiAssistantIcon extends StatefulWidget {
  const AiAssistantIcon({
    super.key,
    this.size = 18,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  State<AiAssistantIcon> createState() => _AiAssistantIconState();
}

class _AiAssistantIconState extends State<AiAssistantIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7500),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations && _controller.isAnimating) {
      _controller.stop();
    } else if (!disableAnimations && !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.color ?? IconTheme.of(context).color ?? Colors.black;

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              size: Size.square(widget.size),
              painter: _AiAssistantIconPainter(
                progress: _controller.value,
                color: effectiveColor,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AiAssistantIconPainter extends CustomPainter {
  const _AiAssistantIconPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  Path _fourPointStar(Offset center, double outerRadius, double innerRatio) {
    final inner = outerRadius * innerRatio;
    return Path()
      ..moveTo(center.dx, center.dy - outerRadius)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + outerRadius, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + outerRadius)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - outerRadius, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final center = Offset(12 * s, 12 * s);
    final orbitRadius = 9.25 * s;

    // 1) Rotating dashed orbital ring + orbiting dot
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * math.pi * 2);
    canvas.translate(-center.dx, -center.dy);

    final ringPaint = Paint()
      ..color = color.withAlpha((0.72 * 255).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * s
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: orbitRadius);
    // Dashed arcs approximating strokeDasharray="16 8 6 8" around circumference ~58.1
    const arcs = <(double startDeg, double sweepDeg)>[
      (0, 99),
      (148, 37),
      (235, 76),
    ];
    for (final (startDeg, sweepDeg) in arcs) {
      canvas.drawArc(
        rect,
        startDeg * math.pi / 180.0,
        sweepDeg * math.pi / 180.0,
        false,
        ringPaint,
      );
    }

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(12 * s, 2.75 * s), 1.45 * s, dotPaint);
    canvas.restore();

    // 2) Breathing central 4-point AI star core
    final corePhase = math.sin(progress * math.pi * 2 * (7.5 / 2.8));
    final coreScale = 0.995 + 0.055 * corePhase;
    final coreOpacity = (0.92 + 0.08 * corePhase).clamp(0.0, 1.0);
    final corePaint = Paint()
      ..color = color.withAlpha((coreOpacity * 255).round())
      ..style = PaintingStyle.fill;
    canvas.drawPath(
      _fourPointStar(center, 5.75 * s * coreScale, 0.27),
      corePaint,
    );

    // 3) Twinkling upper-right secondary accent spark
    final sparkPhase = 0.5 + 0.5 * math.sin(progress * math.pi * 2 * (7.5 / 2.4) + 1.1);
    final sparkScale = 0.72 + 0.36 * sparkPhase;
    final sparkOpacity = (0.45 + 0.55 * sparkPhase).clamp(0.0, 1.0);
    final sparkPaint = Paint()
      ..color = color.withAlpha((sparkOpacity * 255).round())
      ..style = PaintingStyle.fill;
    canvas.drawPath(
      _fourPointStar(Offset(18.3 * s, 7.2 * s), 2.0 * s * sparkScale, 0.30),
      sparkPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _AiAssistantIconPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Crisp Telegram paper-plane icon matching the web SVG glyph.
class TelegramBotIcon extends StatelessWidget {
  const TelegramBotIcon({
    super.key,
    this.size = 16,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _TelegramBotIconPainter(color: color),
      ),
    );
  }
}

class _TelegramBotIconPainter extends CustomPainter {
  const _TelegramBotIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(21.426 * s, 3.574 * s)
      ..lineTo(2.69 * s, 10.42 * s)
      ..cubicTo(
        1.78 * s,
        10.78 * s,
        1.82 * s,
        12.12 * s,
        2.758 * s,
        12.668 * s,
      )
      ..lineTo(7.146 * s, 14.171 * s)
      ..lineTo(8.808 * s, 19.388 * s)
      ..cubicTo(
        9.05 * s,
        20.06 * s,
        9.92 * s,
        20.22 * s,
        10.332 * s,
        19.725 * s,
      )
      ..lineTo(12.762 * s, 17.177 * s)
      ..lineTo(17.224 * s, 20.467 * s)
      ..cubicTo(
        17.98 * s,
        21.02 * s,
        19.04 * s,
        20.59 * s,
        19.188 * s,
        19.734 * s,
      )
      ..lineTo(21.822 * s, 4.784 * s)
      ..cubicTo(
        21.95 * s,
        4.05 * s,
        21.8 * s,
        3.68 * s,
        21.426 * s,
        3.574 * s,
      )
      ..close();

    // Cutout fold highlight inside paper plane for unmistakable Telegram shape
    final fold = Path()
      ..moveTo(17.816 * s, 7.317 * s)
      ..lineTo(10.026 * s, 14.375 * s)
      ..lineTo(9.686 * s, 16.948 * s)
      ..lineTo(8.536 * s, 13.34 * s)
      ..lineTo(17.816 * s, 7.317 * s)
      ..close();

    final combined = Path.combine(PathOperation.difference, path, fold);
    canvas.drawPath(combined, paint);
  }

  @override
  bool shouldRepaint(covariant _TelegramBotIconPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
