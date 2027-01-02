import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Custom duotone editorial icons ported 1:1 from Web `src/components/SidebarIcons.tsx`
/// (24x24 viewBox, strokeWidth 1.75, round caps/joins, active fillOpacity 0.22 vs 0.11)
/// plus brand social icons matching Web `ForFunPage.tsx` and `AuthDialog.tsx`.

abstract class _EditorialIconBase extends StatelessWidget {
  const _EditorialIconBase({
    super.key,
    this.size = 20,
    this.color,
    this.active = false,
  });

  final double size;
  final Color? color;
  final bool active;

  CustomPainter buildPainter(Color resolvedColor, bool isActive);

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.black;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: buildPainter(resolved, active),
      ),
    );
  }
}

abstract class _DuotonePainter extends CustomPainter {
  const _DuotonePainter({required this.color, required this.active});

  final Color color;
  final bool active;

  double get baseFillOpacity => active ? 0.22 : 0.11;

  int alphaFromOpacity(double opacity) => (opacity * 255).round().clamp(0, 255);

  Paint strokePaint(double s, [double width = 1.75]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width * s
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint fillPaint(double opacity) => Paint()
    ..color = color.withAlpha(alphaFromOpacity(opacity))
    ..style = PaintingStyle.fill;

  /// Helper to draw SVG arc path segments (A rx ry x-axis-rotation large-arc sweep x y)
  /// or simple circular arcs centered at (cx, cy).
  void drawCircleArc(
    Canvas canvas,
    double s, {
    required double cx,
    required double cy,
    required double r,
    required double startDeg,
    required double sweepDeg,
    required Paint paint,
  }) {
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx * s, cy * s), radius: r * s),
      startDeg * math.pi / 180.0,
      sweepDeg * math.pi / 180.0,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _DuotonePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.active != active;
}

/// Editorial compose frame — New chat
class NewChatIcon extends _EditorialIconBase {
  const NewChatIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _NewChatPainter(color: resolvedColor, active: isActive);
}

class _NewChatPainter extends _DuotonePainter {
  const _NewChatPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4 * s, 4 * s, 16 * s, 16 * s),
        Radius.circular(4 * s),
      ),
      fillPaint(baseFillOpacity),
    );
    // Open frame
    final frame = Path()
      ..moveTo(12.5 * s, 4 * s)
      ..lineTo(7.5 * s, 4 * s)
      ..arcToPoint(Offset(4 * s, 7.5 * s),
          radius: Radius.circular(3.5 * s), clockwise: false)
      ..lineTo(4 * s, 16.5 * s)
      ..arcToPoint(Offset(7.5 * s, 20 * s),
          radius: Radius.circular(3.5 * s), clockwise: false)
      ..lineTo(16.5 * s, 20 * s)
      ..arcToPoint(Offset(20 * s, 16.5 * s),
          radius: Radius.circular(3.5 * s), clockwise: false)
      ..lineTo(20 * s, 11.5 * s);
    canvas.drawPath(frame, st);

    // Pencil
    final pen = Path()
      ..moveTo(18.6 * s, 3.9 * s)
      ..arcToPoint(Offset(21.15 * s, 6.45 * s),
          radius: Radius.circular(1.8 * s), clockwise: true)
      ..lineTo(13.2 * s, 14.4 * s)
      ..lineTo(9.8 * s, 15.25 * s)
      ..lineTo(10.65 * s, 11.85 * s)
      ..close();
    canvas.drawPath(pen, st);
  }
}

/// Editorial front-page news feed — Home
class HomeFeedIcon extends _EditorialIconBase {
  const HomeFeedIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _HomeFeedPainter(color: resolvedColor, active: isActive);
}

class _HomeFeedPainter extends _DuotonePainter {
  const _HomeFeedPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(3.5 * s, 4 * s, 17 * s, 16 * s),
      Radius.circular(3.5 * s),
    );
    canvas.drawRRect(outer, fillPaint(baseFillOpacity));
    canvas.drawRRect(outer, st);

    final thumb = RRect.fromRectAndRadius(
      Rect.fromLTWH(7 * s, 7.5 * s, 6.5 * s, 5.5 * s),
      Radius.circular(1.25 * s),
    );
    canvas.drawRRect(thumb, fillPaint(active ? 0.35 : 0.18));
    canvas.drawRRect(thumb, st);

    canvas.drawLine(Offset(16.25 * s, 8.5 * s), Offset(17.25 * s, 8.5 * s), st);
    canvas.drawLine(Offset(16.25 * s, 12 * s), Offset(17.25 * s, 12 * s), st);
    canvas.drawLine(Offset(7 * s, 16.25 * s), Offset(17 * s, 16.25 * s), st);
  }
}

/// Sweeping editorial orbital node — AI Research Agent
class AgentOrbitIcon extends _EditorialIconBase {
  const AgentOrbitIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _AgentOrbitPainter(color: resolvedColor, active: isActive);
}

class _AgentOrbitPainter extends _DuotonePainter {
  const _AgentOrbitPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawCircle(
      Offset(12 * s, 12 * s),
      7.5 * s,
      fillPaint(baseFillOpacity),
    );
    final arc1 = Path()
      ..moveTo(4.6 * s, 10.6 * s)
      ..arcToPoint(Offset(16.2 * s, 5.6 * s),
          radius: Radius.circular(7.6 * s), clockwise: true);
    canvas.drawPath(arc1, st);
    final arc2 = Path()
      ..moveTo(19.4 * s, 13.4 * s)
      ..arcToPoint(Offset(7.8 * s, 18.4 * s),
          radius: Radius.circular(7.6 * s), clockwise: true);
    canvas.drawPath(arc2, st);

    final star = Path()
      ..moveTo(12 * s, 7.5 * s)
      ..cubicTo(12.42 * s, 9.9 * s, 14.1 * s, 11.58 * s, 16.5 * s, 12 * s)
      ..cubicTo(14.1 * s, 12.42 * s, 12.42 * s, 14.1 * s, 12 * s, 16.5 * s)
      ..cubicTo(11.58 * s, 14.1 * s, 9.9 * s, 12.42 * s, 7.5 * s, 12 * s)
      ..cubicTo(9.9 * s, 11.58 * s, 11.58 * s, 9.9 * s, 12 * s, 7.5 * s)
      ..close();
    canvas.drawPath(star, fillPaint(active ? 0.45 : 0.2));
    canvas.drawPath(star, st);

    canvas.drawCircle(Offset(18.2 * s, 6.4 * s), 1.15 * s, fillPaint(1.0));
  }
}

/// Editorial acoustic voice wave & studio mic — For Fun Khmer Voice
class ForFunVoiceIcon extends _EditorialIconBase {
  const ForFunVoiceIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _ForFunVoicePainter(color: resolvedColor, active: isActive);
}

class _ForFunVoicePainter extends _DuotonePainter {
  const _ForFunVoicePainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final capsule = RRect.fromRectAndRadius(
      Rect.fromLTWH(8.25 * s, 3.75 * s, 7.5 * s, 11.5 * s),
      Radius.circular(3.75 * s),
    );
    canvas.drawRRect(capsule, fillPaint(active ? 0.3 : 0.14));
    canvas.drawRRect(capsule, st);

    final cradle = Path()
      ..moveTo(5.5 * s, 11.25 * s)
      ..arcToPoint(Offset(18.5 * s, 11.25 * s),
          radius: Radius.circular(6.5 * s), clockwise: false);
    canvas.drawPath(cradle, st);

    canvas.drawLine(Offset(12 * s, 17.75 * s), Offset(12 * s, 20.5 * s), st);
    canvas.drawLine(Offset(8.75 * s, 20.5 * s), Offset(15.25 * s, 20.5 * s), st);
    canvas.drawLine(Offset(3.25 * s, 9.25 * s), Offset(3.25 * s, 11.75 * s), st);
    canvas.drawLine(Offset(20.75 * s, 9.25 * s), Offset(20.75 * s, 11.75 * s), st);
  }
}

/// Editorial orbital waveform disc — Meeting Voice Transcription
class MeetingWaveIcon extends _EditorialIconBase {
  const MeetingWaveIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _MeetingWavePainter(color: resolvedColor, active: isActive);
}

class _MeetingWavePainter extends _DuotonePainter {
  const _MeetingWavePainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawCircle(
      Offset(12 * s, 12 * s),
      8.25 * s,
      fillPaint(active ? 0.26 : 0.12),
    );
    canvas.drawCircle(Offset(12 * s, 12 * s), 8.25 * s, st);

    canvas.drawCircle(
      Offset(7.5 * s, 12 * s),
      (1.75 / 2) * s,
      fillPaint(1.0),
    );
    canvas.drawLine(Offset(9.75 * s, 9.25 * s), Offset(9.75 * s, 14.75 * s), st);
    canvas.drawLine(Offset(12 * s, 7.5 * s), Offset(12 * s, 16.5 * s), st);
    canvas.drawLine(Offset(14.25 * s, 9.75 * s), Offset(14.25 * s, 14.25 * s), st);
    canvas.drawLine(Offset(16.5 * s, 11.25 * s), Offset(16.5 * s, 12.75 * s), st);
  }
}

/// Editorial neural memory sliders — Personalization & Memory
class MemoryNodesIcon extends _EditorialIconBase {
  const MemoryNodesIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _MemoryNodesPainter(color: resolvedColor, active: isActive);
}

class _MemoryNodesPainter extends _DuotonePainter {
  const _MemoryNodesPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4 * s, 4.5 * s, 16 * s, 15 * s),
        Radius.circular(3.5 * s),
      ),
      fillPaint(active ? 0.24 : 0.11),
    );
    canvas.drawLine(Offset(5 * s, 8 * s), Offset(9.5 * s, 8 * s), st);
    canvas.drawLine(Offset(14.5 * s, 8 * s), Offset(19 * s, 8 * s), st);
    canvas.drawCircle(Offset(12 * s, 8 * s), 2.25 * s, fillPaint(active ? 0.45 : 0.2));
    canvas.drawCircle(Offset(12 * s, 8 * s), 2.25 * s, st);

    canvas.drawLine(Offset(5 * s, 16 * s), Offset(12.5 * s, 16 * s), st);
    canvas.drawLine(Offset(17.5 * s, 16 * s), Offset(19 * s, 16 * s), st);
    canvas.drawCircle(Offset(15 * s, 16 * s), 2.25 * s, fillPaint(active ? 0.45 : 0.2));
    canvas.drawCircle(Offset(15 * s, 16 * s), 2.25 * s, st);
  }
}

/// Editorial circular archive arc — Recent
class RecentClockIcon extends _EditorialIconBase {
  const RecentClockIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _RecentClockPainter(color: resolvedColor, active: isActive);
}

class _RecentClockPainter extends _DuotonePainter {
  const _RecentClockPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawCircle(Offset(12 * s, 12 * s), 8.25 * s, fillPaint(baseFillOpacity));

    final arc = Path()
      ..moveTo(4.2 * s, 9.4 * s)
      ..arcToPoint(Offset(6.2 * s, 17.8 * s),
          radius: Radius.circular(8.25 * s), largeArc: true, clockwise: true);
    canvas.drawPath(arc, st);

    final arrow = Path()
      ..moveTo(3.75 * s, 5.75 * s)
      ..lineTo(3.75 * s, 9.5 * s)
      ..lineTo(7.5 * s, 9.5 * s);
    canvas.drawPath(arrow, st);

    final hand = Path()
      ..moveTo(12 * s, 8 * s)
      ..lineTo(12 * s, 12.25 * s)
      ..lineTo(14.75 * s, 14 * s);
    canvas.drawPath(hand, st);
  }
}

/// Editorial bookmark ribbon — Saved Topic
class TopicThreadIcon extends _EditorialIconBase {
  const TopicThreadIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _TopicThreadPainter(color: resolvedColor, active: isActive);
}

class _TopicThreadPainter extends _DuotonePainter {
  const _TopicThreadPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final ribbon = Path()
      ..moveTo(6.5 * s, 4.5 * s)
      ..lineTo(17.5 * s, 4.5 * s)
      ..arcToPoint(Offset(19 * s, 6 * s),
          radius: Radius.circular(1.5 * s), clockwise: true)
      ..lineTo(19 * s, 19.75 * s)
      ..lineTo(12 * s, 16 * s)
      ..lineTo(5 * s, 19.75 * s)
      ..lineTo(5 * s, 6 * s)
      ..arcToPoint(Offset(6.5 * s, 4.5 * s),
          radius: Radius.circular(1.5 * s), clockwise: true)
      ..close();
    canvas.drawPath(ribbon, fillPaint(active ? 0.28 : 0.11));
    canvas.drawPath(ribbon, st);
    canvas.drawLine(Offset(9.5 * s, 9.25 * s), Offset(14.5 * s, 9.25 * s), st);
  }
}

/// Editorial newsroom compass — About Us
class AboutCompassIcon extends _EditorialIconBase {
  const AboutCompassIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _AboutCompassPainter(color: resolvedColor, active: isActive);
}

class _AboutCompassPainter extends _DuotonePainter {
  const _AboutCompassPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawCircle(Offset(12 * s, 12 * s), 8.5 * s, fillPaint(baseFillOpacity));
    canvas.drawCircle(Offset(12 * s, 12 * s), 8.5 * s, st);
    final needle = Path()
      ..moveTo(15.4 * s, 8.6 * s)
      ..lineTo(13.5 * s, 13.5 * s)
      ..lineTo(8.6 * s, 15.4 * s)
      ..lineTo(10.5 * s, 10.5 * s)
      ..close();
    canvas.drawPath(needle, fillPaint(active ? 0.4 : 0.18));
    canvas.drawPath(needle, st);
  }
}

/// Layered curated story cards — What We Do
class WhatWeDoLayersIcon extends _EditorialIconBase {
  const WhatWeDoLayersIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _WhatWeDoLayersPainter(color: resolvedColor, active: isActive);
}

class _WhatWeDoLayersPainter extends _DuotonePainter {
  const _WhatWeDoLayersPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final top = Path()
      ..moveTo(12 * s, 4 * s)
      ..lineTo(3.75 * s, 8.5 * s)
      ..lineTo(12 * s, 13 * s)
      ..lineTo(20.25 * s, 8.5 * s)
      ..close();
    canvas.drawPath(top, fillPaint(active ? 0.28 : 0.14));
    canvas.drawPath(top, st);

    final mid = Path()
      ..moveTo(3.75 * s, 12.75 * s)
      ..lineTo(12 * s, 17.25 * s)
      ..lineTo(20.25 * s, 12.75 * s);
    canvas.drawPath(mid, st);

    final bot = Path()
      ..moveTo(5.5 * s, 16.75 * s)
      ..lineTo(12 * s, 20.25 * s)
      ..lineTo(18.5 * s, 16.75 * s);
    canvas.drawPath(bot, st);
  }
}

/// Editorial document with rules — Terms & Conditions
class TermsDocumentIcon extends _EditorialIconBase {
  const TermsDocumentIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _TermsDocumentPainter(color: resolvedColor, active: isActive);
}

class _TermsDocumentPainter extends _DuotonePainter {
  const _TermsDocumentPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final doc = Path()
      ..moveTo(6.5 * s, 3.75 * s)
      ..lineTo(13.75 * s, 3.75 * s)
      ..lineTo(18.5 * s, 8.5 * s)
      ..lineTo(18.5 * s, 18.75 * s)
      ..arcToPoint(Offset(17 * s, 20.25 * s),
          radius: Radius.circular(1.5 * s), clockwise: true)
      ..lineTo(6.5 * s, 20.25 * s)
      ..arcToPoint(Offset(5 * s, 18.75 * s),
          radius: Radius.circular(1.5 * s), clockwise: true)
      ..lineTo(5 * s, 5.25 * s)
      ..arcToPoint(Offset(6.5 * s, 3.75 * s),
          radius: Radius.circular(1.5 * s), clockwise: true)
      ..close();
    canvas.drawPath(doc, fillPaint(baseFillOpacity));
    canvas.drawPath(doc, st);

    final fold = Path()
      ..moveTo(13.5 * s, 3.75 * s)
      ..lineTo(13.5 * s, 8.25 * s)
      ..arcToPoint(Offset(14.25 * s, 9 * s),
          radius: Radius.circular(0.75 * s), clockwise: false)
      ..lineTo(18.5 * s, 9 * s);
    canvas.drawPath(fold, st);
    canvas.drawLine(Offset(8.5 * s, 12.5 * s), Offset(15.5 * s, 12.5 * s), st);
    canvas.drawLine(Offset(8.5 * s, 16 * s), Offset(13.25 * s, 16 * s), st);
  }
}

/// Sculpted editorial shield — Privacy & Policy
class PrivacyShieldIcon extends _EditorialIconBase {
  const PrivacyShieldIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _PrivacyShieldPainter(color: resolvedColor, active: isActive);
}

class _PrivacyShieldPainter extends _DuotonePainter {
  const _PrivacyShieldPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final shield = Path()
      ..moveTo(12 * s, 3.5 * s)
      ..lineTo(5 * s, 6.5 * s)
      ..lineTo(5 * s, 11.6 * s)
      ..cubicTo(5 * s, 16.25 * s, 8.05 * s, 19.7 * s, 12 * s, 21 * s)
      ..cubicTo(15.95 * s, 19.7 * s, 19 * s, 16.25 * s, 19 * s, 11.6 * s)
      ..lineTo(19 * s, 6.5 * s)
      ..close();
    canvas.drawPath(shield, fillPaint(active ? 0.26 : 0.12));
    canvas.drawPath(shield, st);

    final check = Path()
      ..moveTo(9.25 * s, 12.1 * s)
      ..lineTo(11.15 * s, 14 * s)
      ..lineTo(14.85 * s, 10.15 * s);
    canvas.drawPath(check, st);
  }
}

/// Editorial dispatch envelope — Contact Us
class ContactDispatchIcon extends _EditorialIconBase {
  const ContactDispatchIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _ContactDispatchPainter(color: resolvedColor, active: isActive);
}

class _ContactDispatchPainter extends _DuotonePainter {
  const _ContactDispatchPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final env = RRect.fromRectAndRadius(
      Rect.fromLTWH(3.5 * s, 5.5 * s, 17 * s, 13 * s),
      Radius.circular(3 * s),
    );
    canvas.drawRRect(env, fillPaint(baseFillOpacity));
    canvas.drawRRect(env, st);

    final flap = Path()
      ..moveTo(4.5 * s, 7.5 * s)
      ..lineTo(10.9 * s, 12.2 * s)
      ..quadraticBezierTo(12 * s, 12.9 * s, 13.1 * s, 12.2 * s)
      ..lineTo(19.5 * s, 7.5 * s);
    canvas.drawPath(flap, st);
  }
}

/// Editorial paper-plane — Telegram Mini App
class TelegramMiniAppIcon extends _EditorialIconBase {
  const TelegramMiniAppIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _TelegramMiniAppPainter(color: resolvedColor, active: isActive);
}

class _TelegramMiniAppPainter extends _DuotonePainter {
  const _TelegramMiniAppPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final plane = Path()
      ..moveTo(20.25 * s, 4.75 * s)
      ..lineTo(3.75 * s, 11.1 * s)
      ..cubicTo(3.05 * s, 11.37 * s, 3.08 * s, 12.37 * s, 3.8 * s, 12.6 * s)
      ..lineTo(8 * s, 13.95 * s)
      ..lineTo(9.6 * s, 18.8 * s)
      ..cubicTo(9.82 * s, 19.47 * s, 10.67 * s, 19.62 * s, 11.1 * s, 19.07 * s)
      ..lineTo(13.35 * s, 16.22 * s)
      ..lineTo(17.45 * s, 19.22 * s)
      ..cubicTo(18 * s, 19.62 * s, 18.77 * s, 19.32 * s, 18.92 * s, 18.66 * s)
      ..lineTo(21.22 * s, 5.76 * s)
      ..cubicTo(21.34 * s, 5.06 * s, 20.7 * s, 4.5 * s, 20.25 * s, 4.75 * s)
      ..close();
    canvas.drawPath(plane, fillPaint(active ? 0.28 : 0.14));
    canvas.drawPath(plane, st);
    canvas.drawLine(Offset(8.1 * s, 13.9 * s), Offset(16.5 * s, 8.4 * s), st);
  }
}

/// Editorial Duotone Sun — Light theme
class ThemeSunIcon extends _EditorialIconBase {
  const ThemeSunIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _ThemeSunPainter(color: resolvedColor, active: isActive);
}

class _ThemeSunPainter extends _DuotonePainter {
  const _ThemeSunPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawCircle(Offset(12 * s, 12 * s), 4 * s, fillPaint(active ? 0.3 : 0.16));
    canvas.drawCircle(Offset(12 * s, 12 * s), 4 * s, st);
    canvas.drawLine(Offset(12 * s, 3.5 * s), Offset(12 * s, 5.5 * s), st);
    canvas.drawLine(Offset(12 * s, 18.5 * s), Offset(12 * s, 20.5 * s), st);
    canvas.drawLine(Offset(5.99 * s, 5.99 * s), Offset(7.4 * s, 7.4 * s), st);
    canvas.drawLine(Offset(16.6 * s, 16.6 * s), Offset(18.01 * s, 18.01 * s), st);
    canvas.drawLine(Offset(3.5 * s, 12 * s), Offset(5.5 * s, 12 * s), st);
    canvas.drawLine(Offset(18.5 * s, 12 * s), Offset(20.5 * s, 12 * s), st);
    canvas.drawLine(Offset(5.99 * s, 18.01 * s), Offset(7.4 * s, 16.6 * s), st);
    canvas.drawLine(Offset(16.6 * s, 7.4 * s), Offset(18.01 * s, 5.99 * s), st);
  }
}

/// Editorial Duotone Crescent — Dark theme
class ThemeMoonIcon extends _EditorialIconBase {
  const ThemeMoonIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _ThemeMoonPainter(color: resolvedColor, active: isActive);
}

class _ThemeMoonPainter extends _DuotonePainter {
  const _ThemeMoonPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final moon = Path()
      ..moveTo(19.5 * s, 14.3 * s)
      ..arcToPoint(Offset(9.7 * s, 4.5 * s),
          radius: Radius.circular(7.5 * s), clockwise: true)
      ..arcToPoint(Offset(19.5 * s, 14.3 * s),
          radius: Radius.circular(7.5 * s), largeArc: true, clockwise: false)
      ..close();
    canvas.drawPath(moon, fillPaint(active ? 0.3 : 0.16));
    canvas.drawPath(moon, st);
  }
}

/// Editorial Duotone Split Disc — System theme
class ThemeSystemIcon extends _EditorialIconBase {
  const ThemeSystemIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _ThemeSystemPainter(color: resolvedColor, active: isActive);
}

class _ThemeSystemPainter extends _DuotonePainter {
  const _ThemeSystemPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawCircle(Offset(12 * s, 12 * s), 8.25 * s, st);
    final half = Path()
      ..moveTo(12 * s, 3.75 * s)
      ..arcToPoint(Offset(12 * s, 20.25 * s),
          radius: Radius.circular(8.25 * s), clockwise: true)
      ..close();
    canvas.drawPath(half, fillPaint(active ? 0.35 : 0.22));
    canvas.drawLine(Offset(12 * s, 3.75 * s), Offset(12 * s, 20.25 * s), st);
  }
}

/// Editorial Duotone Sign-in arrow
class SignInIcon extends _EditorialIconBase {
  const SignInIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _SignInPainter(color: resolvedColor, active: isActive);
}

class _SignInPainter extends _DuotonePainter {
  const _SignInPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final door = Path()
      ..moveTo(14.5 * s, 4.5 * s)
      ..lineTo(17.5 * s, 4.5 * s)
      ..arcToPoint(Offset(19.5 * s, 6.5 * s),
          radius: Radius.circular(2 * s), clockwise: true)
      ..lineTo(19.5 * s, 17.5 * s)
      ..arcToPoint(Offset(17.5 * s, 19.5 * s),
          radius: Radius.circular(2 * s), clockwise: true)
      ..lineTo(14.5 * s, 19.5 * s);
    canvas.drawPath(door, st);
    canvas.drawLine(Offset(4.5 * s, 12 * s), Offset(14.5 * s, 12 * s), st);
    final arrow = Path()
      ..moveTo(10.75 * s, 8.25 * s)
      ..lineTo(14.5 * s, 12 * s)
      ..lineTo(10.75 * s, 15.75 * s);
    canvas.drawPath(arrow, st);
  }
}

/// Editorial Duotone Sign-out arrow
class SignOutIcon extends _EditorialIconBase {
  const SignOutIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _SignOutPainter(color: resolvedColor, active: isActive);
}

class _SignOutPainter extends _DuotonePainter {
  const _SignOutPainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    final door = Path()
      ..moveTo(9.5 * s, 4.5 * s)
      ..lineTo(6.5 * s, 4.5 * s)
      ..arcToPoint(Offset(4.5 * s, 6.5 * s),
          radius: Radius.circular(2 * s), clockwise: false)
      ..lineTo(4.5 * s, 17.5 * s)
      ..arcToPoint(Offset(6.5 * s, 19.5 * s),
          radius: Radius.circular(2 * s), clockwise: false)
      ..lineTo(9.5 * s, 19.5 * s);
    canvas.drawPath(door, st);
    canvas.drawLine(Offset(19.5 * s, 12 * s), Offset(9.5 * s, 12 * s), st);
    final arrow = Path()
      ..moveTo(15.75 * s, 8.25 * s)
      ..lineTo(19.5 * s, 12 * s)
      ..lineTo(15.75 * s, 15.75 * s);
    canvas.drawPath(arrow, st);
  }
}

/// Solid brand social icons matching Web `ForFunPage.tsx`
class TelegramSocialIcon extends StatelessWidget {
  const TelegramSocialIcon({super.key, this.size = 16, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _TelegramSocialPainter(color: resolved),
    );
  }
}

class _TelegramSocialPainter extends CustomPainter {
  const _TelegramSocialPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(20.665 * s, 3.717 * s)
      ..lineTo(2.935 * s, 10.554 * s)
      ..cubicTo(1.725 * s, 11.04 * s, 1.732 * s, 11.715 * s, 2.713 * s, 12.016 * s)
      ..lineTo(7.265 * s, 13.436 * s)
      ..lineTo(17.797 * s, 6.791 * s)
      ..cubicTo(18.295 * s, 6.488 * s, 18.75 * s, 6.651 * s, 18.376 * s, 6.983 * s)
      ..lineTo(9.843 * s, 14.684 * s)
      ..lineTo(9.529 * s, 19.376 * s)
      ..cubicTo(9.989 * s, 19.376 * s, 10.192 * s, 19.165 * s, 10.45 * s, 18.916 * s)
      ..lineTo(12.661 * s, 16.766 * s)
      ..lineTo(17.26 * s, 20.163 * s)
      ..cubicTo(18.108 * s, 20.63 * s, 18.717 * s, 20.39 * s, 18.928 * s, 19.378 * s)
      ..lineTo(21.947 * s, 5.15 * s)
      ..cubicTo(22.256 * s, 3.911 * s, 21.474 * s, 3.35 * s, 20.665 * s, 3.717 * s)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TelegramSocialPainter oldDelegate) =>
      oldDelegate.color != color;
}

class FacebookSocialIcon extends StatelessWidget {
  const FacebookSocialIcon({super.key, this.size = 16, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _FacebookSocialPainter(color: resolved),
    );
  }
}

class _FacebookSocialPainter extends CustomPainter {
  const _FacebookSocialPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(13.5 * s, 21 * s)
      ..lineTo(13.5 * s, 12.8 * s)
      ..lineTo(16.26 * s, 12.8 * s)
      ..lineTo(16.67 * s, 9.6 * s)
      ..lineTo(13.5 * s, 9.6 * s)
      ..lineTo(13.5 * s, 7.56 * s)
      ..cubicTo(13.5 * s, 6.63 * s, 13.76 * s, 6 * s, 15.09 * s, 6 * s)
      ..lineTo(16.79 * s, 6 * s)
      ..lineTo(16.79 * s, 3.14 * s)
      ..cubicTo(15.96 * s, 3.04 * s, 15.14 * s, 3 * s, 14.32 * s, 3 * s)
      ..cubicTo(11.87 * s, 3 * s, 10.2 * s, 4.5 * s, 10.2 * s, 7.24 * s)
      ..lineTo(10.2 * s, 9.6 * s)
      ..lineTo(7.44 * s, 9.6 * s)
      ..lineTo(7.44 * s, 12.8 * s)
      ..lineTo(10.2 * s, 12.8 * s)
      ..lineTo(10.2 * s, 21 * s)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FacebookSocialPainter oldDelegate) =>
      oldDelegate.color != color;
}

class XSocialIcon extends StatelessWidget {
  const XSocialIcon({super.key, this.size = 16, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _XSocialPainter(color: resolved),
    );
  }
}

class _XSocialPainter extends CustomPainter {
  const _XSocialPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final outer = Path()
      ..moveTo(18.244 * s, 2.25 * s)
      ..lineTo(21.552 * s, 2.25 * s)
      ..lineTo(14.325 * s, 10.51 * s)
      ..lineTo(22.827 * s, 21.75 * s)
      ..lineTo(16.17 * s, 21.75 * s)
      ..lineTo(10.956 * s, 14.933 * s)
      ..lineTo(4.99 * s, 21.75 * s)
      ..lineTo(1.68 * s, 21.75 * s)
      ..lineTo(9.41 * s, 12.915 * s)
      ..lineTo(1.254 * s, 2.25 * s)
      ..lineTo(8.08 * s, 2.25 * s)
      ..lineTo(12.793 * s, 8.481 * s)
      ..close()
      ..moveTo(17.083 * s, 19.77 * s)
      ..lineTo(18.916 * s, 19.77 * s)
      ..lineTo(7.084 * s, 4.126 * s)
      ..lineTo(5.117 * s, 4.126 * s)
      ..close()
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(outer, paint);
  }

  @override
  bool shouldRepaint(covariant _XSocialPainter oldDelegate) =>
      oldDelegate.color != color;
}

class LinkedInSocialIcon extends StatelessWidget {
  const LinkedInSocialIcon({super.key, this.size = 16, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _LinkedInSocialPainter(color: resolved),
    );
  }
}

class _LinkedInSocialPainter extends CustomPainter {
  const _LinkedInSocialPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(3.56 * s, 8.5 * s, 3.38 * s, 11 * s), paint);
    canvas.drawCircle(Offset(5.25 * s, 5.47 * s), 1.97 * s, paint);
    final body = Path()
      ..moveTo(20.44 * s, 13.02 * s)
      ..cubicTo(20.44 * s, 9.99 * s, 18.82 * s, 8.58 * s, 16.66 * s, 8.58 * s)
      ..cubicTo(14.92 * s, 8.58 * s, 14.14 * s, 9.54 * s, 13.7 * s, 10.21 * s)
      ..lineTo(13.7 * s, 8.5 * s)
      ..lineTo(10.32 * s, 8.5 * s)
      ..lineTo(10.32 * s, 19.5 * s)
      ..lineTo(13.7 * s, 19.5 * s)
      ..lineTo(13.7 * s, 13.36 * s)
      ..cubicTo(13.7 * s, 13.03 * s, 13.72 * s, 12.7 * s, 13.82 * s, 12.46 * s)
      ..cubicTo(14.08 * s, 11.81 * s, 14.68 * s, 11.13 * s, 15.69 * s, 11.13 * s)
      ..cubicTo(17.01 * s, 11.13 * s, 17.54 * s, 12.13 * s, 17.54 * s, 13.6 * s)
      ..lineTo(17.54 * s, 19.5 * s)
      ..lineTo(20.92 * s, 19.5 * s)
      ..lineTo(20.92 * s, 13.02 * s)
      ..close();
    canvas.drawPath(body, paint);
  }

  @override
  bool shouldRepaint(covariant _LinkedInSocialPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Official blue rounded badge for LinkedIn Sign-In button
class LinkedInBadgeIcon extends StatelessWidget {
  const LinkedInBadgeIcon({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0A66C2),
        borderRadius: BorderRadius.circular(size * 0.2),
      ),
      alignment: Alignment.center,
      child: LinkedInSocialIcon(size: size * 0.72, color: Colors.white),
    );
  }
}

/// Official sky-blue circle badge for Telegram Sign-In button
class TelegramBadgeIcon extends StatelessWidget {
  const TelegramBadgeIcon({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Color(0xFF229ED9),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Padding(
        padding: EdgeInsets.only(right: size * 0.06),
        child: TelegramSocialIcon(size: size * 0.62, color: Colors.white),
      ),
    );
  }
}

/// Editorial duotone trend-line frame — Markets (Gold, Crypto & FX)
class MarketsPulseIcon extends _EditorialIconBase {
  const MarketsPulseIcon({super.key, super.size, super.color, super.active});

  @override
  CustomPainter buildPainter(Color resolvedColor, bool isActive) =>
      _MarketsPulsePainter(color: resolvedColor, active: isActive);
}

class _MarketsPulsePainter extends _DuotonePainter {
  const _MarketsPulsePainter({required super.color, required super.active});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final st = strokePaint(s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3.5 * s, 4.5 * s, 17 * s, 15 * s),
        Radius.circular(3.5 * s),
      ),
      fillPaint(baseFillOpacity),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3.5 * s, 4.5 * s, 17 * s, 15 * s),
        Radius.circular(3.5 * s),
      ),
      st,
    );
    final pulse = Path()
      ..moveTo(6.8 * s, 14.2 * s)
      ..lineTo(10.0 * s, 11.0 * s)
      ..lineTo(12.8 * s, 13.4 * s)
      ..lineTo(17.0 * s, 8.8 * s);
    canvas.drawPath(pulse, st);
    final arrow = Path()
      ..moveTo(14.5 * s, 8.8 * s)
      ..lineTo(17.0 * s, 8.8 * s)
      ..lineTo(17.0 * s, 11.3 * s);
    canvas.drawPath(arrow, st);
  }
}

