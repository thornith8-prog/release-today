import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';

/// Semantic posture detected from window dimensions and platform [DisplayFeature]s.
///
/// Works natively on Android foldables via Jetpack WindowManager (exposed by
/// Flutter's `MediaQuery.displayFeaturesOf`) and adapts cleanly for iOS
/// foldables, split-screen, Slide Over, and Stage Manager via dynamic window size.
enum FoldPosture {
  /// Narrow outer cover display when a foldable is folded closed (`width < 380dp`).
  compactCover,

  /// Standard single-pane phone viewport.
  standard,

  /// Unfolded flat book / square-ish display (`600..959dp`, near `1:1` or `4:3`).
  unfoldedFlat,

  /// Half-opened vertical fold/hinge (Book mode).
  halfOpenedBook,

  /// Half-opened horizontal fold/hinge (Tabletop / Flex mode).
  halfOpenedTabletop,
}

/// Snapshot of foldable geometry and posture for the current [BuildContext].
@immutable
class FoldableLayoutInfo {
  const FoldableLayoutInfo({
    required this.size,
    required this.posture,
    this.hingeFeature,
  });

  final Size size;
  final FoldPosture posture;
  final DisplayFeature? hingeFeature;

  /// Bounds of the active hinge/fold feature in global logical coordinates, if any.
  Rect? get hingeBounds => hingeFeature?.bounds;

  /// Whether the display is a narrow folded outer cover screen (`< 380dp`).
  bool get isCompactCover => posture == FoldPosture.compactCover;

  /// Whether the device has a physical vertical fold or hinge separating left/right halves.
  bool get hasVerticalHinge {
    final rect = hingeBounds;
    if (rect == null) return false;
    return rect.height >= rect.width && rect.height >= size.height * 0.45;
  }

  /// Whether the device has a physical horizontal fold or hinge separating top/bottom halves.
  bool get hasHorizontalHinge {
    final rect = hingeBounds;
    if (rect == null) return false;
    return rect.width > rect.height && rect.width >= size.width * 0.45;
  }

  /// Whether the device is physically bent into Book mode (vertical half-open hinge).
  bool get isBookPosture => posture == FoldPosture.halfOpenedBook;

  /// Whether the device is physically bent into Tabletop / Flex mode (horizontal half-open hinge).
  bool get isTabletopPosture => posture == FoldPosture.halfOpenedTabletop;

  /// Whether the viewport resembles an unfolded square / `4:3` foldable inner display.
  bool get isUnfoldedSquare {
    if (size.width < 600 || size.height < 480) return false;
    final aspect = size.width / math.max(1.0, size.height);
    return aspect >= 0.78 && aspect <= 1.42;
  }

  /// Returns true when the app should present a side-by-side dual-pane workspace.
  bool shouldUseTwoPane({double minWidth = 840}) {
    if (hasVerticalHinge && size.width >= 580) return true;
    return size.width >= minWidth;
  }

  /// Computes a safe minimum gap width around a physical hinge/fold.
  double get hingeGapSize {
    final rect = hingeBounds;
    if (rect == null) return 0;
    final raw = hasVerticalHinge ? rect.width : rect.height;
    return math.max(raw, 16.0);
  }

  /// Resolves the best [FoldableLayoutInfo] for the given [context].
  static FoldableLayoutInfo of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final features =
        MediaQuery.maybeDisplayFeaturesOf(context) ?? const <DisplayFeature>[];

    DisplayFeature? activeFeature;
    for (final feature in features) {
      final isFoldOrHinge = feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      if (!isFoldOrHinge) continue;

      final rect = feature.bounds;
      if (rect.isEmpty && feature.state == DisplayFeatureState.unknown) {
        continue;
      }

      // Prefer a physically separating hinge or half-opened fold.
      if (activeFeature == null ||
          feature.state == DisplayFeatureState.postureHalfOpened ||
          feature.type == DisplayFeatureType.hinge) {
        activeFeature = feature;
        if (feature.state == DisplayFeatureState.postureHalfOpened) {
          break;
        }
      }
    }

    if (activeFeature != null) {
      final rect = activeFeature.bounds;
      final isVertical = rect.height >= rect.width;
      final isHalfOpen =
          activeFeature.state == DisplayFeatureState.postureHalfOpened;
      if (isHalfOpen) {
        return FoldableLayoutInfo(
          size: size,
          posture: isVertical
              ? FoldPosture.halfOpenedBook
              : FoldPosture.halfOpenedTabletop,
          hingeFeature: activeFeature,
        );
      }
      if (isVertical && size.width >= 580) {
        return FoldableLayoutInfo(
          size: size,
          posture: FoldPosture.unfoldedFlat,
          hingeFeature: activeFeature,
        );
      }
      if (!isVertical && size.height >= 580) {
        return FoldableLayoutInfo(
          size: size,
          posture: FoldPosture.unfoldedFlat,
          hingeFeature: activeFeature,
        );
      }
    }

    if (size.width < 380) {
      return FoldableLayoutInfo(
        size: size,
        posture: FoldPosture.compactCover,
      );
    }

    if (size.width >= 600 && size.height >= 480) {
      final aspect = size.width / math.max(1.0, size.height);
      if (aspect >= 0.78 && aspect <= 1.42) {
        return FoldableLayoutInfo(
          size: size,
          posture: FoldPosture.unfoldedFlat,
        );
      }
    }

    return FoldableLayoutInfo(
      size: size,
      posture: FoldPosture.standard,
    );
  }
}

/// Broadcasts persistent shell chrome insets so nested [FoldableTwoPane] widgets
/// align accurately with physical hinges without extra layout frames.
class FoldableChromeScope extends InheritedWidget {
  const FoldableChromeScope({
    super.key,
    required this.leadingInset,
    required this.topInset,
    required super.child,
  });

  /// Horizontal width occupied by persistent navigation rail/sidebar on the left.
  final double leadingInset;

  /// Vertical height occupied by persistent top bar and status bar padding.
  final double topInset;

  static FoldableChromeScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<FoldableChromeScope>();
  }

  @override
  bool updateShouldNotify(FoldableChromeScope oldWidget) {
    return oldWidget.leadingInset != leadingInset ||
        oldWidget.topInset != topInset;
  }
}
