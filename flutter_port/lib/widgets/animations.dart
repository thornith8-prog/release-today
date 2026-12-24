import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Page-open fade + translateY(10->0) + scale(0.994->1.0) matching React `.page-enter`.
class PageEnterTransition extends StatefulWidget {
  const PageEnterTransition({
    super.key,
    required this.routeKey,
    required this.child,
  });

  final String routeKey;
  final Widget child;

  @override
  State<PageEnterTransition> createState() => _PageEnterTransitionState();
}

class _PageEnterTransitionState extends State<PageEnterTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _translateY;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.16, 1, 0.3, 1),
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _translateY = Tween<double>(begin: 10.0, end: 0.0).animate(curve);
    _scale = Tween<double>(begin: 0.994, end: 1.0).animate(curve);
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant PageEnterTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.routeKey != widget.routeKey) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: Offset(0, _translateY.value),
            child: Transform.scale(
              scale: _scale.value,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Animated sidebar item matching React sidebar click ripple, press scale 0.97,
/// left vertical active pill indicator (scaleY 0.25->1), and icon pop (0.86->1.10->1.0).
class AnimatedSidebarTile extends StatefulWidget {
  const AnimatedSidebarTile({
    super.key,
    required this.label,
    this.icon,
    this.iconWidget,
    required this.onTap,
    this.isActive = false,
    this.trailing,
    this.dense = false,
  }) : assert(icon != null || iconWidget != null);

  final String label;
  final IconData? icon;
  final Widget? iconWidget;
  final VoidCallback onTap;
  final bool isActive;
  final Widget? trailing;
  final bool dense;

  @override
  State<AnimatedSidebarTile> createState() => _AnimatedSidebarTileState();
}

class _AnimatedSidebarTileState extends State<AnimatedSidebarTile>
    with TickerProviderStateMixin {
  late final AnimationController _rippleController;
  late final AnimationController _iconPopController;
  late final Animation<double> _iconScale;

  bool _pressed = false;
  bool _hovered = false;
  Offset _rippleOrigin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
    );
    _iconPopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _iconScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.86, end: 1.10)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.10, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 45,
      ),
    ]).animate(_iconPopController);

    if (widget.isActive) {
      _iconPopController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedSidebarTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _iconPopController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _rippleController.dispose();
    _iconPopController.dispose();
    super.dispose();
  }

  void _triggerRipple(Offset localPosition) {
    setState(() {
      _rippleOrigin = localPosition;
    });
    _rippleController.forward(from: 0.0);
    _iconPopController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bgColor = widget.isActive
        ? c.accentSoft
        : (_hovered ? c.accentSoft.withAlpha(165) : Colors.transparent);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) {
          setState(() => _pressed = true);
          _triggerRipple(details.localPosition);
        },
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 150),
          curve: const Cubic(0.16, 1, 0.3, 1),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              color: bgColor,
              child: Stack(
                children: [
                  // Tap-origin radial ripple
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _rippleController,
                      builder: (context, _) {
                        if (!_rippleController.isAnimating &&
                            _rippleController.value == 0) {
                          return const SizedBox.shrink();
                        }
                        final t = const Cubic(0.16, 1, 0.3, 1)
                            .transform(_rippleController.value);
                        return CustomPaint(
                          painter: _SidebarRipplePainter(
                            origin: _rippleOrigin,
                            progress: t,
                            color: c.ink,
                          ),
                        );
                      },
                    ),
                  ),
                  // Active left vertical pill indicator
                  Positioned(
                    left: 3,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: widget.isActive ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: AnimatedScale(
                          scale: widget.isActive ? 1.0 : 0.25,
                          duration: const Duration(milliseconds: 220),
                          curve: const Cubic(0.16, 1, 0.3, 1),
                          child: Container(
                            width: 3,
                            height: 16,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Tile content
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: widget.dense ? 8 : 10,
                    ),
                    child: Row(
                      children: [
                        AnimatedBuilder(
                          animation: _iconPopController,
                          builder: (context, child) {
                            final scale = _iconPopController.isAnimating
                                ? _iconScale.value
                                : 1.0;
                            return Transform.scale(scale: scale, child: child);
                          },
                          child: widget.iconWidget ??
                              Icon(
                                widget.icon!,
                                size: 18,
                                color: widget.isActive ? c.accent : c.muted,
                              ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: widget.isActive
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: widget.isActive ? c.ink : c.ink.withAlpha(220),
                            ),
                          ),
                        ),
                        if (widget.trailing != null) widget.trailing!,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarRipplePainter extends CustomPainter {
  _SidebarRipplePainter({
    required this.origin,
    required this.progress,
    required this.color,
  });

  final Offset origin;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final maxRadius = math.max(size.width, size.height) * 1.15;
    final radius = maxRadius * progress;
    final alpha = ((1.0 - progress) * 0.22 * 255).round().clamp(0, 255);
    final paint = Paint()
      ..color = color.withAlpha(alpha)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(origin, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _SidebarRipplePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.origin != origin ||
        oldDelegate.color != color;
  }
}

/// Mobile drawer backdrop fade (200ms) + slide-in panel (240ms).
class AnimatedDrawerOverlay extends StatefulWidget {
  const AnimatedDrawerOverlay({
    super.key,
    required this.isOpen,
    required this.onDismiss,
    required this.child,
    this.width = 280,
  });

  final bool isOpen;
  final VoidCallback onDismiss;
  final Widget child;
  final double width;

  @override
  State<AnimatedDrawerOverlay> createState() => _AnimatedDrawerOverlayState();
}

class _AnimatedDrawerOverlayState extends State<AnimatedDrawerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _backdropOpacity;
  late final Animation<double> _panelSlide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 220),
      value: widget.isOpen ? 1.0 : 0.0,
    );
    _backdropOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.2, 0, 0, 1),
    );
    _panelSlide = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.2, 0, 0, 1),
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedDrawerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen != oldWidget.isOpen) {
      if (widget.isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.value == 0.0 && !widget.isOpen) {
          return const SizedBox.shrink();
        }
        return Positioned.fill(
          child: Stack(
            children: [
              GestureDetector(
                onTap: widget.onDismiss,
                child: Container(
                  color: Colors.black
                      .withAlpha((_backdropOpacity.value * 0.45 * 255).round()),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: widget.width,
                child: GestureDetector(
                  onHorizontalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) < -280) {
                      widget.onDismiss();
                    }
                  },
                  child: Transform.translate(
                    offset: Offset((1.0 - _panelSlide.value) * -widget.width, 0),
                    child: widget.child,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Chat item appear animation (420ms, Cubic(0.215, 0.61, 0.355, 1), opacity 0->1, translateY 14->0).
class ChatAppearAnimation extends StatefulWidget {
  const ChatAppearAnimation({
    super.key,
    required this.child,
    this.delayMs = 0,
  });

  final Widget child;
  final int delayMs;

  @override
  State<ChatAppearAnimation> createState() => _ChatAppearAnimationState();
}

class _ChatAppearAnimationState extends State<ChatAppearAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _offsetY;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.215, 0.61, 0.355, 1),
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _offsetY = Tween<double>(begin: 14.0, end: 0.0).animate(curved);

    if (widget.delayMs > 0) {
      _timer = Timer(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _controller.forward();
      });
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: Offset(0, _offsetY.value),
            child: child,
          ),
        );
      },
    );
  }
}

/// 1400ms diagonal shimmer skeleton box matching React `.shimmer-bg`.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
  });

  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkMode;
    final baseColor = c.field;
    final highlightColor =
        isDark ? const Color(0xFF1E2842) : const Color(0xFFE0E7F5);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = _controller.value * 2.4 - 1.2;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(slide - 0.8, -0.3),
              end: Alignment(slide + 0.8, 0.3),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}

/// 3 bouncing typing dots (7x7, 1200ms cycle, -3px bounce, staggered 0/200/400ms).
class TypingDotsIndicator extends StatefulWidget {
  const TypingDotsIndicator({super.key, this.color});

  final Color? color;

  @override
  State<TypingDotsIndicator> createState() => _TypingDotsIndicatorState();
}

class _TypingDotsIndicatorState extends State<TypingDotsIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _dotOffset(double phase) {
    final t = (_controller.value + phase) % 1.0;
    if (t < 0.35) {
      return -3.0 * math.sin((t / 0.35) * math.pi);
    }
    return 0.0;
  }

  double _dotOpacity(double phase) {
    final t = (_controller.value + phase) % 1.0;
    if (t < 0.35) {
      return 0.45 + 0.55 * math.sin((t / 0.35) * math.pi);
    }
    return 0.45;
  }

  @override
  Widget build(BuildContext context) {
    final dotColor = widget.color ?? context.colors.muted;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = 1.0 - (index * 0.166);
            return Padding(
              padding: EdgeInsets.only(right: index < 2 ? 4 : 0),
              child: Transform.translate(
                offset: Offset(0, _dotOffset(phase)),
                child: Opacity(
                  opacity: _dotOpacity(phase),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Rotating AI search shimmer phrases (1800ms rotation + 1600ms gradient shimmer sweep + 280ms slide-up).
class AiTextShimmer extends StatefulWidget {
  const AiTextShimmer({
    super.key,
    required this.phrases,
    this.style,
  });

  final List<String> phrases;
  final TextStyle? style;

  @override
  State<AiTextShimmer> createState() => _AiTextShimmerState();
}

class _AiTextShimmerState extends State<AiTextShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;
  Timer? _phraseTimer;
  int _phraseIndex = 0;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    if (widget.phrases.length > 1) {
      _phraseTimer = Timer.periodic(const Duration(milliseconds: 1800), (_) {
        if (mounted) {
          setState(() {
            _phraseIndex = (_phraseIndex + 1) % widget.phrases.length;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _phraseTimer?.cancel();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = widget.phrases.isNotEmpty
        ? widget.phrases[_phraseIndex % widget.phrases.length]
        : '';

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: const Cubic(0.16, 1, 0.3, 1),
      transitionBuilder: (child, anim) {
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.25),
              end: Offset.zero,
            ).animate(anim),
            child: child,
          ),
        );
      },
      child: AnimatedBuilder(
        key: ValueKey(_phraseIndex),
        animation: _shimmerController,
        builder: (context, _) {
          final pos = _shimmerController.value * 2.4 - 0.7;
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) {
              return LinearGradient(
                begin: Alignment(pos - 0.5, 0),
                end: Alignment(pos + 0.5, 0),
                colors: [c.muted, c.accent, c.muted],
                stops: const [0.0, 0.5, 1.0],
              ).createShader(bounds);
            },
            child: Text(
              text,
              style: widget.style ??
                  TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: c.muted,
                  ),
            ),
          );
        },
      ),
    );
  }
}

/// Typewriter streaming reveal with ` ▍` cursor and memory cache so items don't replay.
class StreamingText extends StatefulWidget {
  const StreamingText({
    super.key,
    required this.text,
    required this.cacheKey,
    this.style,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
    this.speedMs = 18,
    this.charsPerTick = 2,
    this.startDelayMs = 0,
    this.animate = true,
  });

  final String text;
  final String cacheKey;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;
  final int speedMs;
  final int charsPerTick;
  final int startDelayMs;
  final bool animate;

  static final Set<String> _completedKeys = <String>{};

  static void clearHistory() => _completedKeys.clear();

  @override
  State<StreamingText> createState() => _StreamingTextState();
}

class _StreamingTextState extends State<StreamingText> {
  Timer? _delayTimer;
  Timer? _tickTimer;
  int _visibleCount = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _initStream();
  }

  @override
  void didUpdateWidget(covariant StreamingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey || oldWidget.text != widget.text) {
      _cancelTimers();
      _initStream();
    }
  }

  void _cancelTimers() {
    _delayTimer?.cancel();
    _tickTimer?.cancel();
  }

  void _initStream() {
    final fullLen = widget.text.length;
    if (!widget.animate ||
        fullLen == 0 ||
        StreamingText._completedKeys.contains(widget.cacheKey)) {
      _visibleCount = fullLen;
      _done = true;
      return;
    }

    _visibleCount = 0;
    _done = false;

    void startTicking() {
      _tickTimer = Timer.periodic(
        Duration(milliseconds: widget.speedMs),
        (timer) {
          if (!mounted) {
            timer.cancel();
            return;
          }
          final next = (_visibleCount + widget.charsPerTick).clamp(0, fullLen);
          final finished = next >= fullLen;
          if (finished) {
            timer.cancel();
            if (StreamingText._completedKeys.length > 500) {
              StreamingText._completedKeys.clear();
            }
            StreamingText._completedKeys.add(widget.cacheKey);
          }
          setState(() {
            _visibleCount = next;
            _done = finished;
          });
        },
      );
    }

    if (widget.startDelayMs > 0) {
      _delayTimer = Timer(Duration(milliseconds: widget.startDelayMs), startTicking);
    } else {
      startTicking();
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slice = _done
        ? widget.text
        : '${widget.text.substring(0, _visibleCount.clamp(0, widget.text.length))} ▍';
    return Text(
      slice,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
    );
  }
}
