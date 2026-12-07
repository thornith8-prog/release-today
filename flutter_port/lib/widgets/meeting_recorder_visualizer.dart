import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

enum VisualizerPhase {
  idle,
  recording,
  paused,
  uploading,
  streaming,
  done,
}

/// Real-time voice-tune telemetry passed to [MeetingRecorderVisualizer].
@immutable
class VoiceTuneSnapshot {
  const VoiceTuneSnapshot({
    this.level = 0.0,
    this.bass = 0.0,
    this.mid = 0.0,
    this.treble = 0.0,
    this.pitchNorm = 0.45,
    this.peakPulse = 0.0,
    this.isSpeaking = false,
  });

  static const VoiceTuneSnapshot idle = VoiceTuneSnapshot();

  final double level;
  final double bass;
  final double mid;
  final double treble;
  final double pitchNorm;
  final double peakPulse;
  final bool isSpeaking;
}

class _SpherePoint {
  const _SpherePoint({
    required this.x,
    required this.y,
    required this.z,
    required this.lat,
    required this.lon,
    required this.seed,
  });

  final double x;
  final double y;
  final double z;
  final double lat;
  final double lon;
  final double seed;
}

class _RibbonConfig {
  const _RibbonConfig({
    required this.tiltX,
    required this.tiltY,
    required this.tiltZ,
    required this.arcSpan,
    required this.curtainWidth,
    required this.speed,
    required this.radiusScale,
    required this.strands,
    required this.samples,
    required this.waveFreq,
    required this.foldTwist,
    required this.phaseOffset,
    required this.hueShift,
  });

  final double tiltX;
  final double tiltY;
  final double tiltZ;
  final double arcSpan;
  final double curtainWidth;
  final double speed;
  final double radiusScale;
  final int strands;
  final int samples;
  final double waveFreq;
  final double foldTwist;
  final double phaseOffset;
  final double hueShift;
}

class _SonicRipple {
  _SonicRipple({
    required this.pitch,
    required this.strength,
  });

  double age = 0.0;
  final double maxAge = 1.05;
  final double pitch;
  final double strength;
}

final List<_SpherePoint> _corePoints = () {
  const count = 340;
  final points = <_SpherePoint>[];
  final goldenAngle = math.pi * (3 - math.sqrt(5));
  for (var i = 0; i < count; i += 1) {
    final y = 1 - (i / (count - 1)) * 2;
    final radiusAtY = math.sqrt(math.max(0.0, 1 - y * y));
    final theta = goldenAngle * i;
    final x = math.cos(theta) * radiusAtY;
    final z = math.sin(theta) * radiusAtY;
    points.add(
      _SpherePoint(
        x: x,
        y: y,
        z: z,
        lat: math.asin(y.clamp(-1.0, 1.0)),
        lon: theta % (math.pi * 2),
        seed: (i * 0.61803398875) % 1.0,
      ),
    );
  }
  return points;
}();

const List<_RibbonConfig> _ribbons = [
  _RibbonConfig(
    tiltX: 0.52,
    tiltY: 0.25,
    tiltZ: -0.45,
    arcSpan: math.pi * 1.42,
    curtainWidth: 0.64,
    speed: 0.62,
    radiusScale: 1.0,
    strands: 20,
    samples: 56,
    waveFreq: 2.4,
    foldTwist: 1.15,
    phaseOffset: 0.0,
    hueShift: 0.0,
  ),
  _RibbonConfig(
    tiltX: -0.78,
    tiltY: 0.68,
    tiltZ: 0.56,
    arcSpan: math.pi * 1.32,
    curtainWidth: 0.58,
    speed: -0.48,
    radiusScale: 0.94,
    strands: 18,
    samples: 52,
    waveFreq: 2.1,
    foldTwist: -1.05,
    phaseOffset: 2.15,
    hueShift: 0.55,
  ),
  _RibbonConfig(
    tiltX: 1.15,
    tiltY: -0.42,
    tiltZ: 0.88,
    arcSpan: math.pi * 1.15,
    curtainWidth: 0.44,
    speed: 0.36,
    radiusScale: 1.05,
    strands: 14,
    samples: 46,
    waveFreq: 1.8,
    foldTwist: 0.88,
    phaseOffset: 4.3,
    hueShift: 0.28,
  ),
];

/// Deep violet -> electric magenta -> luminous cyan palette matching the holographic orb reference.
Color _samplePalette(double t, double intensity, double alpha) {
  final wrapped = ((t % 1.0) + 1.0) % 1.0;
  double r;
  double g;
  double b;

  if (wrapped < 0.36) {
    final k = wrapped / 0.36;
    r = 92 + (236 - 92) * k;
    g = 46 + (48 - 46) * k;
    b = 214 + (196 - 214) * k;
  } else if (wrapped < 0.72) {
    final k = (wrapped - 0.36) / 0.36;
    r = 236 + (34 - 236) * k;
    g = 48 + (218 - 48) * k;
    b = 196 + (242 - 196) * k;
  } else {
    final k = (wrapped - 0.72) / 0.28;
    r = 34 + (92 - 34) * k;
    g = 218 + (46 - 218) * k;
    b = 242 + (214 - 242) * k;
  }

  final boost = intensity.clamp(0.0, 1.0) * 0.38;
  r = (r + (255 - r) * boost).clamp(0.0, 255.0);
  g = (g + (255 - g) * boost).clamp(0.0, 255.0);
  b = (b + (255 - b) * boost).clamp(0.0, 255.0);

  return Color.fromARGB(
    (alpha.clamp(0.0, 1.0) * 255).round(),
    r.round(),
    g.round(),
    b.round(),
  );
}

class _VisualizerClock extends ChangeNotifier {
  double simTime = 1.4;
  double smoothedLevel = 0.08;
  double smoothedBass = 0.0;
  double smoothedMid = 0.0;
  double smoothedTreble = 0.0;
  double smoothedPitch = 0.45;
  double smoothedEnergy = 0.25;
  double rippleCooldown = 0.0;
  VisualizerPhase phase = VisualizerPhase.idle;
  final List<_SonicRipple> ripples = [];

  void step(
    double dt,
    double rawAudioLevel,
    VoiceTuneSnapshot? tune,
    VisualizerPhase nextPhase,
  ) {
    phase = nextPhase;
    final isRecording = nextPhase == VisualizerPhase.recording;

    final rawLevel = isRecording ? (tune?.level ?? rawAudioLevel) : 0.0;
    final rawBass = isRecording ? (tune?.bass ?? rawAudioLevel * 0.75) : 0.0;
    final rawMid = isRecording ? (tune?.mid ?? rawAudioLevel) : 0.0;
    final rawTreble = isRecording ? (tune?.treble ?? rawAudioLevel * 0.6) : 0.0;
    final rawPitch = isRecording && (tune?.isSpeaking ?? rawAudioLevel > 0.08)
        ? (tune?.pitchNorm ?? 0.45)
        : 0.45;
    final rawPulse = isRecording ? (tune?.peakPulse ?? 0.0) : 0.0;

    final double targetLevel;
    final double targetSpeed;

    switch (nextPhase) {
      case VisualizerPhase.recording:
        targetLevel = math.pow(rawLevel.clamp(0.0, 1.0), 0.78).toDouble();
        targetSpeed = 0.45 + smoothedLevel * 1.95 + smoothedTreble * 0.55;
        break;
      case VisualizerPhase.uploading:
        targetLevel = 0.38;
        targetSpeed = 1.85;
        break;
      case VisualizerPhase.streaming:
        targetLevel = 0.22;
        targetSpeed = 0.85;
        break;
      case VisualizerPhase.paused:
        targetLevel = 0.03;
        targetSpeed = 0.14;
        break;
      case VisualizerPhase.idle:
      case VisualizerPhase.done:
        targetLevel = 0.08;
        targetSpeed = 0.52;
        break;
    }

    final levelLerp =
        targetLevel > smoothedLevel ? math.min(1.0, dt * 18.0) : math.min(1.0, dt * 6.5);
    final bandLerp = math.min(1.0, dt * 13.0);
    final pitchLerp = math.min(1.0, dt * 6.0);

    smoothedLevel += (targetLevel - smoothedLevel) * levelLerp;
    smoothedBass += (rawBass - smoothedBass) * bandLerp;
    smoothedMid += (rawMid - smoothedMid) * bandLerp;
    smoothedTreble += (rawTreble - smoothedTreble) * bandLerp;
    smoothedPitch += (rawPitch - smoothedPitch) * pitchLerp;
    smoothedEnergy += (targetSpeed - smoothedEnergy) * math.min(1.0, dt * 7.5);
    simTime += dt * smoothedEnergy;

    // Spawn syllable-triggered expanding sonic ripples
    rippleCooldown = math.max(0.0, rippleCooldown - dt);
    if (isRecording &&
        rawPulse > 0.28 &&
        rippleCooldown <= 0.0 &&
        ripples.length < 5) {
      ripples.add(
        _SonicRipple(
          pitch: smoothedPitch,
          strength: (rawPulse * 0.75 + smoothedLevel * 0.45).clamp(0.0, 1.0),
        ),
      );
      rippleCooldown = 0.24;
    }

    for (var i = ripples.length - 1; i >= 0; i -= 1) {
      ripples[i].age += dt;
      if (ripples[i].age >= ripples[i].maxAge) {
        ripples.removeAt(i);
      }
    }

    notifyListeners();
  }

  void notifyStatic(VisualizerPhase nextPhase) {
    phase = nextPhase;
    notifyListeners();
  }
}

class MeetingRecorderVisualizer extends StatefulWidget {
  const MeetingRecorderVisualizer({
    super.key,
    required this.phase,
    required this.audioLevel,
    this.voiceTune,
    this.frozen = false,
  });

  final VisualizerPhase phase;
  final ValueListenable<double> audioLevel;
  final ValueListenable<VoiceTuneSnapshot>? voiceTune;
  final bool frozen;

  @override
  State<MeetingRecorderVisualizer> createState() =>
      _MeetingRecorderVisualizerState();
}

class _MeetingRecorderVisualizerState extends State<MeetingRecorderVisualizer>
    with SingleTickerProviderStateMixin {
  final _VisualizerClock _clock = _VisualizerClock();
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _clock.phase = widget.phase;
    _ticker = createTicker(_onTick);
    if (!widget.frozen) {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(covariant MeetingRecorderVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) {
      _clock.notifyStatic(widget.phase);
    }
    if (oldWidget.frozen != widget.frozen) {
      if (widget.frozen) {
        _ticker.stop();
        _lastElapsed = Duration.zero;
        _clock.notifyStatic(widget.phase);
      } else if (!_ticker.isActive) {
        _lastElapsed = Duration.zero;
        _ticker.start();
      }
    }
  }

  void _onTick(Duration elapsed) {
    final dtSec = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastElapsed = elapsed;
    _clock.step(
      dtSec,
      widget.audioLevel.value,
      widget.voiceTune?.value,
      widget.phase,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _HolographicOrbPainter(_clock),
        size: Size.infinite,
      ),
    );
  }
}

class _HolographicOrbPainter extends CustomPainter {
  _HolographicOrbPainter(this.clock) : super(repaint: clock);

  final _VisualizerClock clock;

  static (double, double, double) _rotate3D(
    double x,
    double y,
    double z,
    double rx,
    double ry,
    double rz,
  ) {
    final cosX = math.cos(rx);
    final sinX = math.sin(rx);
    final y1 = y * cosX - z * sinX;
    final z1 = y * sinX + z * cosX;

    final cosY = math.cos(ry);
    final sinY = math.sin(ry);
    final x2 = x * cosY + z1 * sinY;
    final z2 = -x * sinY + z1 * cosY;

    final cosZ = math.cos(rz);
    final sinZ = math.sin(rz);
    final x3 = x2 * cosZ - y1 * sinZ;
    final y3 = x2 * sinZ + y1 * cosZ;

    return (x3, y3, z2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final width = size.width;
    final height = size.height;
    final cx = width * 0.5;
    final cy = height * 0.44;
    final baseRadius = math.min(width, height) * 0.335;
    final scaleFactor = (baseRadius / 145.0).clamp(0.8, 1.35);
    final focal = baseRadius * 3.8;

    final time = clock.simTime;
    final level = clock.smoothedLevel;
    final bass = clock.smoothedBass;
    final mid = clock.smoothedMid;
    final treble = clock.smoothedTreble;
    final pitch = clock.smoothedPitch;
    final activePhase = clock.phase;
    final isRecording = activePhase == VisualizerPhase.recording;

    final pitchShift = isRecording ? (pitch - 0.45) * 0.48 : 0.0;

    // 1. Deep midnight-indigo backdrop
    final bgRect = Offset.zero & size;
    canvas.drawRect(bgRect, Paint()..color = const Color(0xFF040424));

    // Voice-tune atmospheric radial halo behind orb
    final haloRadius = baseRadius * (1.36 + level * 0.42 + bass * 0.24);
    final List<Color> haloColors;
    if (isRecording) {
      final innerR = (182 - pitch * 145).round().clamp(0, 255);
      final innerG = (48 + pitch * 168).round().clamp(0, 255);
      final innerB = (234 + pitch * 16).round().clamp(0, 255);
      final midR = (126 - pitch * 96).round().clamp(0, 255);
      final midG = (88 + pitch * 124).round().clamp(0, 255);
      final midB = (224 + pitch * 26).round().clamp(0, 255);

      final innerAlpha = (0.18 + level * 0.26 + bass * 0.12).clamp(0.0, 0.52);
      final midAlpha = (0.09 + level * 0.14 + treble * 0.08).clamp(0.0, 0.30);

      haloColors = [
        Color.fromRGBO(innerR, innerG, innerB, innerAlpha),
        Color.fromRGBO(midR, midG, midB, midAlpha),
        const Color(0x00040424),
      ];
    } else if (activePhase == VisualizerPhase.uploading) {
      haloColors = const [
        Color.fromRGBO(34, 211, 238, 0.24),
        Color.fromRGBO(192, 38, 211, 0.13),
        Color(0x00040424),
      ];
    } else {
      haloColors = const [
        Color.fromRGBO(109, 40, 217, 0.16),
        Color.fromRGBO(14, 116, 144, 0.08),
        Color(0x00040424),
      ];
    }

    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: haloColors,
        stops: const [0.0, 0.52, 1.0],
      ).createShader(
        Rect.fromCircle(center: Offset(cx, cy), radius: haloRadius),
      );
    canvas.drawRect(bgRect, haloPaint);

    final double phaseDim = activePhase == VisualizerPhase.paused
        ? 0.56
        : activePhase == VisualizerPhase.idle
            ? 0.88
            : 1.0;

    // 1b. Expanding Syllable-Triggered Sonic Shockwave Ripples
    if (clock.ripples.isNotEmpty) {
      final ripplePaint = Paint()
        ..style = PaintingStyle.stroke
        ..blendMode = BlendMode.plus;
      for (final rip in clock.ripples) {
        final progress = (rip.age / rip.maxAge).clamp(0.0, 1.0);
        final easeOut = 1.0 - math.pow(1.0 - progress, 2.4).toDouble();
        final ringRadius =
            baseRadius * (0.68 + easeOut * (0.72 + rip.strength * 0.28));
        final ringAlpha =
            (1.0 - progress) * (0.28 + rip.strength * 0.26) * phaseDim;
        if (ringAlpha <= 0.01) continue;

        ripplePaint
          ..color = _samplePalette(
            0.24 + rip.pitch * 0.42,
            0.55 + rip.strength * 0.35,
            ringAlpha,
          )
          ..strokeWidth = math.max(0.75, (2.2 - progress * 1.5) * scaleFactor);
        canvas.drawCircle(Offset(cx, cy), ringRadius, ripplePaint);
      }
    }

    // 2. Core 3D Fibonacci Particle Sphere
    final dotPaint = Paint()
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.plus;

    final coreRotY = time * 0.44;
    final coreRotX = math.sin(time * 0.28) * 0.4 + 0.24;
    final coreRadius = isRecording
        ? baseRadius * (0.52 + level * 0.1 + bass * 0.06)
        : baseRadius * (0.56 + level * 0.06);

    for (var i = 0; i < _corePoints.length; i += 1) {
      final pt = _corePoints[i];
      final binVal = isRecording
          ? (level * (0.55 + 0.45 * math.sin(i * 0.7 + time * 6.5)))
              .clamp(0.0, 1.0)
          : 0.0;

      final absLat = pt.lat.abs() / (math.pi * 0.5);
      final bandEnergy = isRecording
          ? (1.0 - absLat) * bass * 0.08 +
              (1.0 - (absLat - 0.5).abs() * 2.0) * mid * 0.09 +
              absLat * treble * 0.1
          : 0.0;

      final pitchWaveFreq = isRecording ? 3.2 + pitch * 3.8 : 4.0;
      final ripple = 1.0 +
          math.sin(
                  pt.lat * pitchWaveFreq + time * (1.8 + level * 1.6) + pt.lon * 2) *
              (0.025 + level * 0.075 + mid * 0.04) +
          binVal * 0.11 +
          bandEnergy;

      final (rx, ry, rz) = _rotate3D(
        pt.x * ripple,
        pt.y * ripple,
        pt.z * ripple,
        coreRotX,
        coreRotY,
        time * 0.15,
      );

      final persp = focal / (focal - rz * coreRadius);
      final sx = cx + rx * coreRadius * persp;
      final sy = cy + ry * coreRadius * persp;

      final depthNorm = (rz + 1.0) * 0.5;
      final alpha = math.min(
        0.92,
        (0.14 + depthNorm * 0.62 + binVal * 0.18 + treble * 0.1) * phaseDim,
      );
      final dotSize = math.min(
        2.6 * scaleFactor,
        (0.68 + depthNorm * 0.92 + binVal * 0.55 + bass * 0.22) *
            persp *
            scaleFactor,
      );

      final colorT = 0.12 +
          pitchShift +
          (pt.lat / math.pi + 0.5) * 0.5 +
          math.sin(time * 0.4 + pt.seed * 6.0) * 0.08;

      dotPaint.color = _samplePalette(
        colorT,
        depthNorm * 0.45 + level * 0.4 + binVal * 0.28 + treble * 0.2,
        alpha,
      );
      canvas.drawCircle(Offset(sx, sy), math.max(0.55, dotSize), dotPaint);
    }

    // 3. Flowing 3D Luminous Striated Acoustic Ribbon Curtains
    final double waveAmpBase;
    switch (activePhase) {
      case VisualizerPhase.recording:
        waveAmpBase = 0.16 + level * 0.28 + mid * 0.14 + bass * 0.08;
        break;
      case VisualizerPhase.uploading:
        waveAmpBase = 0.3;
        break;
      case VisualizerPhase.streaming:
        waveAmpBase = 0.23;
        break;
      case VisualizerPhase.paused:
        waveAmpBase = 0.12;
        break;
      case VisualizerPhase.idle:
      case VisualizerPhase.done:
        waveAmpBase = 0.2;
        break;
    }

    final pitchFreqScale = isRecording ? 0.78 + pitch * 0.74 : 1.0;

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..blendMode = BlendMode.plus;

    for (var rIdx = 0; rIdx < _ribbons.length; rIdx += 1) {
      final ribbon = _ribbons[rIdx];
      final orbT = time * ribbon.speed + ribbon.phaseOffset;

      final rotX = ribbon.tiltX +
          math.sin(time * 0.36 + rIdx * 1.7) * (0.4 + level * 0.22);
      final rotY = ribbon.tiltY + orbT * 0.78;
      final rotZ = ribbon.tiltZ +
          math.cos(time * 0.31 + rIdx * 1.3) * (0.34 + bass * 0.18);

      final dynamicWaveFreq = ribbon.waveFreq * pitchFreqScale;

      for (var s = 0; s < ribbon.strands; s += 1) {
        final vNorm =
            ribbon.strands > 1 ? (s / (ribbon.strands - 1)) * 2 - 1 : 0.0;
        final isRimStrand = s == 0 || s == ribbon.strands - 1;
        final edgeEmphasis = isRimStrand
            ? 1.58 + treble * 0.28
            : 1.0 - math.pow(vNorm.abs(), 2.1).toDouble() * 0.48;

        var prevX = 0.0;
        var prevY = 0.0;
        var hasPrev = false;

        for (var k = 0; k < ribbon.samples; k += 1) {
          final u = k / (ribbon.samples - 1);
          final arcFade = math.sin(u * math.pi);

          final binEnergy = isRecording
              ? (level *
                      (0.5 +
                          0.5 *
                              math.sin(u * math.pi * 6.0 + time * 5.2 + rIdx)))
                  .clamp(0.0, 1.0)
              : 0.0;

          final theta = (u - 0.5) * ribbon.arcSpan + orbT * 0.52;
          final foldWave = math.sin(
                  u * math.pi * dynamicWaveFreq +
                      time * (1.7 + level * 1.35) +
                      rIdx) *
              waveAmpBase;
          final crossRipple = math.cos(
                  vNorm * (2.1 + pitch * 1.2) +
                      u * math.pi * 2.8 -
                      time * 2.05) *
              (0.09 + level * 0.24 + binEnergy * 0.26);

          final phi = vNorm * ribbon.curtainWidth +
              foldWave * (0.68 + 0.32 * math.cos(vNorm * math.pi * 0.5)) +
              crossRipple;

          final radial = baseRadius *
              ribbon.radiusScale *
              (0.88 +
                  (isRecording ? bass * 0.1 + level * 0.08 : 0.0) +
                  math.sin(u * math.pi * (2.0 + pitch * 0.85) +
                          vNorm * ribbon.foldTwist +
                          time * 1.4) *
                      (0.11 + waveAmpBase * 0.42) +
                  binEnergy * 0.28);

          final cosPhi = math.cos(phi);
          final px = radial * cosPhi * math.cos(theta);
          final py = radial * math.sin(phi);
          final pz = radial * cosPhi * math.sin(theta);

          final (rx, ry, rz) = _rotate3D(px, py, pz, rotX, rotY, rotZ);

          final persp = focal / (focal - rz);
          final sx = cx + rx * persp;
          final sy = cy + ry * persp;

          if (hasPrev && arcFade > 0.04) {
            final depthNorm = ((rz / baseRadius + 1.1) / 2.2).clamp(0.0, 1.0);
            final crestGlow = math
                .pow(
                  math.sin(u * math.pi * dynamicWaveFreq + time * 1.7).abs(),
                  1.4,
                )
                .toDouble();

            final strokeAlpha = math.min(
              0.96,
              (0.08 +
                      depthNorm * 0.26 +
                      crestGlow * 0.18 +
                      binEnergy * 0.34 +
                      (isRecording ? level * 0.14 : 0.0)) *
                  arcFade *
                  edgeEmphasis *
                  phaseDim,
            );

            if (strokeAlpha > 0.025) {
              final palettePos = ribbon.hueShift +
                  pitchShift +
                  u * 0.72 +
                  (vNorm + 1.0) * 0.12 +
                  math.sin(time * 0.35) * 0.06;
              final segColor = _samplePalette(
                palettePos,
                (isRimStrand ? 0.85 : 0.36) +
                    crestGlow * 0.42 +
                    level * 0.38 +
                    binEnergy * 0.32 +
                    treble * 0.22,
                strokeAlpha,
              );

              strokePaint
                ..color = segColor
                ..strokeWidth = (isRimStrand
                        ? (1.2 +
                                depthNorm * 0.95 +
                                level * 0.75 +
                                binEnergy * 0.45) *
                            persp
                        : (0.65 + depthNorm * 0.48 + binEnergy * 0.35) * persp) *
                    scaleFactor;

              canvas.drawLine(Offset(prevX, prevY), Offset(sx, sy), strokePaint);
            }
          }

          prevX = sx;
          prevY = sy;
          hasPrev = true;
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HolographicOrbPainter oldDelegate) =>
      oldDelegate.clock != clock;
}
