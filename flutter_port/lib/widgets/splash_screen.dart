import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Signature 5-layer animated splash screen preserving every exact geometric
/// detail of the Release Today logo (hollow "R" monogram, rounded play triangle,
/// left vertical spine + upward flare, top-right orbital arc, bottom-right
/// orbital arc).
///
/// Works identically across Android, iOS, macOS, Windows, Linux, and Web.
class BrandSplashOverlay extends StatefulWidget {
  const BrandSplashOverlay({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  State<BrandSplashOverlay> createState() => _BrandSplashOverlayState();
}

class _BrandSplashOverlayState extends State<BrandSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _dismissed = false;
  bool _exiting = false;
  Timer? _skipTimer;

  static const Duration _totalDuration = Duration(milliseconds: 2450);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _totalDuration,
    );

    if (!widget.enabled) {
      _dismissed = true;
      return;
    }

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _dismissed = true);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduceMotion) {
        _controller.value = 0.78;
        _skipTimer = Timer(const Duration(milliseconds: 420), _dismiss);
      } else {
        _controller.forward();
      }
    });
  }

  void _dismiss() {
    if (_dismissed || _exiting) return;
    _skipTimer?.cancel();
    setState(() => _exiting = true);
    _skipTimer = Timer(const Duration(milliseconds: 360), () {
      if (mounted) {
        setState(() => _dismissed = true);
      }
    });
  }

  @override
  void dispose() {
    _skipTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) {
      return widget.child;
    }

    final c = context.colors;
    final isDark = context.isDarkMode;
    final logoTint = isDark ? Colors.white : const Color(0xFF0F172A);
    final accent = c.accent;
    final cyan = c.aiCyan;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final emblemSize = (screenWidth * 0.42).clamp(148.0, 196.0);

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 340),
            curve: const Cubic(0.22, 1, 0.36, 1),
            opacity: _exiting ? 0.0 : 1.0,
            child: IgnorePointer(
              ignoring: _exiting,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _dismiss,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;

                    // Stage timings normalized over 2450ms
                    double seg(double startMs, double endMs, Curve curve) {
                      final s = startMs / 2450.0;
                      final e = endMs / 2450.0;
                      if (t <= s) return 0.0;
                      if (t >= e) return 1.0;
                      return curve.transform((t - s) / (e - s));
                    }

                    const easeOutExpo = Cubic(0.16, 1, 0.3, 1);
                    const easeOutCubic = Cubic(0.22, 1, 0.36, 1);

                    final aura = seg(0, 1400, easeOutCubic);
                    final rIn = seg(40, 620, easeOutExpo);
                    final playIn = seg(180, 800, easeOutExpo);
                    final leftIn = seg(360, 1040, easeOutExpo);
                    final topIn = seg(440, 1120, easeOutExpo);
                    final bottomIn = seg(500, 1180, easeOutExpo);

                    // Micro-pulse when all 5 pieces lock together
                    final lockRaw = seg(1020, 1570, Curves.linear);
                    final lockPulse = lockRaw == 0.0 || lockRaw == 1.0
                        ? 1.0
                        : 1.0 + 0.045 * math.sin(lockRaw * math.pi);

                    // Expanding shockwave ring
                    final ringProgress = seg(980, 1880, easeOutExpo);
                    final ringOpacity = ringProgress == 0.0
                        ? 0.0
                        : (ringProgress < 0.25
                            ? (ringProgress / 0.25) * 0.72
                            : (1.0 - (ringProgress - 0.25) / 0.75) * 0.72);
                    final ringScale = 0.76 + ringProgress * 0.50;

                    // Specular sheen sweep
                    final sheen = seg(1020, 1880, Curves.easeInOut);

                    // Wordmark & slim progress line
                    final wordIn = seg(720, 1300, easeOutExpo);
                    final barFill = seg(720, 1870, easeOutCubic);

                    // Seamless exit curtain
                    final exitFade = seg(1950, 2450, easeOutCubic);
                    final overallOpacity = (1.0 - exitFade).clamp(0.0, 1.0);
                    final stageScale = 1.0 + exitFade * 0.06;

                    return Opacity(
                      opacity: overallOpacity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(0, -0.12),
                            radius: 0.92,
                            colors: isDark
                                ? const [
                                    Color(0xFF0F1C33),
                                    Color(0xFF060A12),
                                    Color(0xFF020408),
                                  ]
                                : [
                                    Color.alphaBlend(
                                      accent.withAlpha(22),
                                      c.surface,
                                    ),
                                    c.surface,
                                  ],
                            stops: isDark ? const [0.0, 0.58, 1.0] : const [0.0, 0.75],
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Ambient glowing aura
                            Opacity(
                              opacity: (aura < 0.55
                                      ? aura / 0.55 * 0.92
                                      : 0.92 - (aura - 0.55) / 0.45 * 0.25)
                                  .clamp(0.0, 1.0),
                              child: Transform.scale(
                                scale: 0.55 + aura * 0.50,
                                child: Container(
                                  width: emblemSize * 2.15,
                                  height: emblemSize * 2.15,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        cyan.withAlpha(isDark ? 68 : 42),
                                        accent.withAlpha(isDark ? 42 : 24),
                                        Colors.transparent,
                                      ],
                                      stops: const [0.0, 0.42, 0.78],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Logo assembly + wordmark
                            Transform.scale(
                              scale: stageScale,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: emblemSize,
                                    height: emblemSize,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      clipBehavior: Clip.none,
                                      children: [
                                        // Shockwave orbital lock ring
                                        if (ringOpacity > 0.01)
                                          Positioned(
                                            left: -18,
                                            right: -18,
                                            top: -18,
                                            bottom: -18,
                                            child: Opacity(
                                              opacity: ringOpacity.clamp(0.0, 1.0),
                                              child: Transform.scale(
                                                scale: ringScale,
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: Color.lerp(
                                                        accent,
                                                        cyan,
                                                        0.65,
                                                      )!,
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),

                                        // 5-piece exact logo signature assembly
                                        Transform.scale(
                                          scale: lockPulse,
                                          child: SizedBox(
                                            width: emblemSize,
                                            height: emblemSize,
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                // Layer 1: Inner hollow "R"
                                                _LogoLayer(
                                                  assetPath:
                                                      'assets/images/splash/logo_r.png',
                                                  tint: logoTint,
                                                  opacity: rIn,
                                                  scale: 0.62 + rIn * 0.38,
                                                  offset: Offset.zero,
                                                  angle: 0.0,
                                                ),
                                                // Layer 2: Rounded play triangle
                                                _LogoLayer(
                                                  assetPath:
                                                      'assets/images/splash/logo_play.png',
                                                  tint: logoTint,
                                                  opacity: playIn,
                                                  scale: 0.82 + playIn * 0.18,
                                                  offset: Offset(
                                                    -16.0 * (1.0 - playIn),
                                                    0.0,
                                                  ),
                                                  angle: 0.0,
                                                ),
                                                // Layer 3: Left arc + spine + upward flare
                                                _LogoLayer(
                                                  assetPath:
                                                      'assets/images/splash/logo_left.png',
                                                  tint: logoTint,
                                                  opacity: leftIn,
                                                  scale: 0.92 + leftIn * 0.08,
                                                  offset: Offset(
                                                    -24.0 * (1.0 - leftIn),
                                                    18.0 * (1.0 - leftIn),
                                                  ),
                                                  angle:
                                                      -0.175 * (1.0 - leftIn),
                                                ),
                                                // Layer 4: Top-right orbital arc + flare
                                                _LogoLayer(
                                                  assetPath:
                                                      'assets/images/splash/logo_top.png',
                                                  tint: logoTint,
                                                  opacity: topIn,
                                                  scale: 0.92 + topIn * 0.08,
                                                  offset: Offset(
                                                    20.0 * (1.0 - topIn),
                                                    -24.0 * (1.0 - topIn),
                                                  ),
                                                  angle: 0.227 * (1.0 - topIn),
                                                ),
                                                // Layer 5: Bottom-right orbital arc + flare
                                                _LogoLayer(
                                                  assetPath:
                                                      'assets/images/splash/logo_bottom.png',
                                                  tint: logoTint,
                                                  opacity: bottomIn,
                                                  scale: 0.92 + bottomIn * 0.08,
                                                  offset: Offset(
                                                    -16.0 * (1.0 - bottomIn),
                                                    24.0 * (1.0 - bottomIn),
                                                  ),
                                                  angle:
                                                      -0.227 * (1.0 - bottomIn),
                                                ),

                                                // Specular sheen strictly masked to logo silhouette
                                                if (sheen > 0.0 && sheen < 1.0)
                                                  _LogoSheenOverlay(
                                                    progress: sheen,
                                                    cyan: cyan,
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  Opacity(
                                    opacity: wordIn,
                                    child: Transform.translate(
                                      offset: Offset(0, 12.0 * (1.0 - wordIn)),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'RELEASE TODAY',
                                            style: TextStyle(
                                              fontSize: 19,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 4.2,
                                              color: isDark
                                                  ? const Color(0xFFF1F5F9)
                                                  : const Color(0xFF0F172A),
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Container(
                                            width: 122,
                                            height: 2.5,
                                            decoration: BoxDecoration(
                                              color: (isDark
                                                      ? Colors.white
                                                      : const Color(0xFF0F172A))
                                                  .withAlpha(32),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            alignment: Alignment.centerLeft,
                                            child: FractionallySizedBox(
                                              widthFactor: barFill,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    colors: [accent, cyan],
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LogoLayer extends StatelessWidget {
  const _LogoLayer({
    required this.assetPath,
    required this.tint,
    required this.opacity,
    required this.scale,
    required this.offset,
    required this.angle,
  });

  final String assetPath;
  final Color tint;
  final double opacity;
  final double scale;
  final Offset offset;
  final double angle;

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0.001) return const SizedBox.shrink();
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: offset,
        child: Transform.rotate(
          angle: angle,
          child: Transform.scale(
            scale: scale,
            child: Image.asset(
              assetPath,
              fit: BoxFit.contain,
              color: tint,
              colorBlendMode: BlendMode.srcIn,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoSheenOverlay extends StatelessWidget {
  const _LogoSheenOverlay({
    required this.progress,
    required this.cyan,
  });

  final double progress;
  final Color cyan;

  @override
  Widget build(BuildContext context) {
    final center = -0.6 + progress * 2.2;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) {
        return LinearGradient(
          begin: const Alignment(-1.0, -0.35),
          end: const Alignment(1.0, 0.35),
          colors: [
            Colors.transparent,
            cyan.withAlpha(210),
            Colors.white.withAlpha(245),
            Colors.transparent,
          ],
          stops: [
            (center - 0.28).clamp(0.0, 1.0),
            (center - 0.06).clamp(0.0, 1.0),
            (center + 0.04).clamp(0.0, 1.0),
            (center + 0.26).clamp(0.0, 1.0),
          ],
        ).createShader(bounds);
      },
      child: Image.asset(
        'assets/images/splash_logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      ),
    );
  }
}
