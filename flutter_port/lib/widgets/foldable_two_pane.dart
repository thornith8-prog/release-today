import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/foldable_utils.dart';

/// Hinge-aware two-pane container for foldable Android & iOS layouts.
///
/// Automatically picks the best arrangement:
/// - **Physical vertical hinge/fold (Book mode)**: splits left & right around
///   the exact hinge bounds so content is never hidden beneath a seam.
/// - **Physical horizontal hinge/fold (Tabletop / Flex mode)**: splits top &
///   bottom around the exact horizontal crease when [supportTabletop] is true.
/// - **Flat wide unfolded / tablet / desktop**: splits horizontally using
///   [firstPaneFlex] / [secondPaneFlex] with a subtle hairline divider.
/// - **Phone / outer folded cover screen**: renders [singlePaneBuilder] (or
///   stacked column fallback).
class FoldableTwoPane extends StatelessWidget {
  const FoldableTwoPane({
    super.key,
    required this.firstPane,
    required this.secondPane,
    this.singlePaneFallback,
    this.twoPaneMinWidth = 840,
    this.firstPaneRatio = 0.46,
    this.flatGap = 20,
    this.showDivider = true,
    this.supportTabletop = true,
    this.padding = EdgeInsets.zero,
    this.firstPaneTopAlign = true,
  });

  final Widget firstPane;
  final Widget secondPane;
  final Widget? singlePaneFallback;
  final double twoPaneMinWidth;
  final double firstPaneRatio;
  final double flatGap;
  final bool showDivider;
  final bool supportTabletop;
  final EdgeInsetsGeometry padding;
  final bool firstPaneTopAlign;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final info = FoldableLayoutInfo.of(context);
    final chrome = FoldableChromeScope.maybeOf(context);
    final leadingInset = chrome?.leadingInset ?? 0.0;
    final topInset = chrome?.topInset ?? 0.0;

    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          final maxH = constraints.maxHeight;
          final hinge = info.hingeBounds;

          // 1. Tabletop / Flex Mode (horizontal hinge dividing top & bottom)
          if (supportTabletop &&
              info.isTabletopPosture &&
              hinge != null &&
              maxH.isFinite &&
              maxH >= 420) {
            final localTop = (hinge.top - topInset).clamp(160.0, maxH - 180.0);
            final gap = math.max(hinge.height, 18.0);
            final bottomH = math.max(0.0, maxH - localTop - gap);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: localTop, child: firstPane),
                SizedBox(
                  height: gap,
                  child: showDivider
                      ? Center(child: Divider(height: 1, color: c.line))
                      : null,
                ),
                SizedBox(height: bottomH, child: secondPane),
              ],
            );
          }

          // 2. Vertical Hinge / Book Mode (left & right around physical seam)
          if (info.hasVerticalHinge && hinge != null && maxW >= 540) {
            final localLeft =
                (hinge.left - leadingInset).clamp(180.0, maxW - 180.0);
            final gap = math.max(hinge.width, 18.0);
            final rightW = math.max(0.0, maxW - localLeft - gap);
            return Row(
              crossAxisAlignment: firstPaneTopAlign
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: localLeft, child: firstPane),
                SizedBox(
                  width: gap,
                  child: showDivider
                      ? Center(
                          child: VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: c.line.withAlpha(170),
                          ),
                        )
                      : null,
                ),
                SizedBox(width: rightW, child: secondPane),
              ],
            );
          }

          // 3. Flat wide unfolded screen / iPad Split View / Desktop
          if (maxW >= twoPaneMinWidth) {
            final ratio = firstPaneRatio.clamp(0.30, 0.65);
            final dividerSpace = showDivider ? flatGap : flatGap;
            final usableW = math.max(0.0, maxW - dividerSpace);
            final leftW = usableW * ratio;
            final rightW = math.max(0.0, usableW - leftW);
            return Row(
              crossAxisAlignment: firstPaneTopAlign
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: leftW, child: firstPane),
                SizedBox(
                  width: dividerSpace,
                  child: showDivider
                      ? Center(
                          child: VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: c.line,
                          ),
                        )
                      : null,
                ),
                SizedBox(width: rightW, child: secondPane),
              ],
            );
          }

          // 4. Compact phone / outer cover screen fallback
          if (singlePaneFallback != null) {
            return singlePaneFallback!;
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              firstPane,
              SizedBox(height: math.max(16.0, flatGap)),
              secondPane,
            ],
          );
        },
      ),
    );
  }
}

/// Positions modal dialogs or toast overlays cleanly inside one pane when a
/// physical vertical hinge splits the screen so buttons and text inputs never
/// sit directly across the fold crease.
class FoldableSafeOverlay extends StatelessWidget {
  const FoldableSafeOverlay({
    super.key,
    required this.child,
    this.preferRightPane = true,
  });

  final Widget child;
  final bool preferRightPane;

  @override
  Widget build(BuildContext context) {
    final info = FoldableLayoutInfo.of(context);
    final hinge = info.hingeBounds;
    if (!info.hasVerticalHinge || hinge == null || info.size.width < 580) {
      return child;
    }

    final leftInset = preferRightPane ? hinge.right : 0.0;
    final rightInset = preferRightPane ? 0.0 : (info.size.width - hinge.left);

    return Padding(
      padding: EdgeInsets.only(
        left: leftInset.clamp(0.0, info.size.width * 0.55),
        right: rightInset.clamp(0.0, info.size.width * 0.55),
      ),
      child: child,
    );
  }
}
