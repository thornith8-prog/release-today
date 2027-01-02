import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../utils/market_utils.dart';
import 'animations.dart';

class MarketHistoryChart extends StatefulWidget {
  const MarketHistoryChart({
    super.key,
    required this.title,
    this.subtitle,
    required this.points,
    required this.loading,
    required this.emptyText,
    required this.singlePointText,
    required this.highLabel,
    required this.lowLabel,
    required this.latestLabel,
    required this.changeLabel,
    required this.formatValue,
  });

  final String title;
  final String? subtitle;
  final List<MarketHistoryPoint> points;
  final bool loading;
  final String emptyText;
  final String singlePointText;
  final String highLabel;
  final String lowLabel;
  final String latestLabel;
  final String changeLabel;
  final String Function(double? value) formatValue;

  @override
  State<MarketHistoryChart> createState() => _MarketHistoryChartState();
}

class _MarketHistoryChartState extends State<MarketHistoryChart> {
  int? _activeIndex;

  void _updatePointer(double localX, double width) {
    final pts = widget.points;
    if (pts.length < 2 || width <= 0) return;
    final clamped = (localX / width).clamp(0.0, 1.0);
    final idx = (clamped * (pts.length - 1)).round().clamp(0, pts.length - 1);
    if (idx != _activeIndex) {
      setState(() => _activeIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pts = widget.points;

    double? minVal;
    double? maxVal;
    double? firstVal;
    double? lastVal;
    double? pctChange;

    if (pts.isNotEmpty) {
      minVal = pts.first.value;
      maxVal = pts.first.value;
      for (final p in pts) {
        if (p.value < minVal!) minVal = p.value;
        if (p.value > maxVal!) maxVal = p.value;
      }
      firstVal = pts.first.value;
      lastVal = pts.last.value;
      if (pts.length >= 2 && firstVal != 0) {
        pctChange = ((lastVal - firstVal) / firstVal) * 100.0;
      }
    }

    final isPositive = pctChange == null ? null : pctChange >= 0;
    final trendColor = isPositive == null
        ? c.accent
        : (isPositive ? c.aiCyan : c.danger);
    final activePoint = (_activeIndex != null &&
            _activeIndex! >= 0 &&
            _activeIndex! < pts.length)
        ? pts[_activeIndex!]
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                  if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        widget.subtitle!,
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ),
                ],
              ),
              if (activePoint != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      widget.formatValue(activePoint.value),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                        fontFamily: AppTheme.monoFontFamily,
                        fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      formatMarketTimestamp(activePoint.rawTime),
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Body
          if (widget.loading)
            const ShimmerBox(
              height: 168,
              borderRadius: BorderRadius.all(Radius.circular(10)),
            )
          else if (pts.isEmpty)
            Container(
              height: 128,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.field.withAlpha(110),
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                widget.emptyText,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            )
          else if (pts.length == 1)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.field.withAlpha(110),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.formatValue(pts.first.value),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                      fontFamily: AppTheme.monoFontFamily,
                      fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatMarketTimestamp(pts.first.rawTime),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.singlePointText,
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              height: 176,
              width: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final chartWidth = constraints.maxWidth;
                  return MouseRegion(
                    onHover: (e) => _updatePointer(e.localPosition.dx, chartWidth),
                    onExit: (_) => setState(() => _activeIndex = null),
                    child: GestureDetector(
                      onTapDown: (d) =>
                          _updatePointer(d.localPosition.dx, chartWidth),
                      onHorizontalDragUpdate: (d) =>
                          _updatePointer(d.localPosition.dx, chartWidth),
                      onHorizontalDragEnd: (_) =>
                          setState(() => _activeIndex = null),
                      child: CustomPaint(
                        size: Size(chartWidth, 176),
                        painter: _HistoryLinePainter(
                          points: pts,
                          lineColor: trendColor,
                          gridColor: c.line,
                          bgColor: c.card,
                          activeIndex: _activeIndex,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatMarketDateShort(pts.first.rawTime),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                Text(
                  formatMarketDateShort(pts.last.rawTime),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ],

          // Stats footer
          if (!widget.loading && pts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(color: c.line, height: 1),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 10,
              children: [
                _StatItem(
                  label: widget.latestLabel,
                  value: widget.formatValue(lastVal),
                  color: c.ink,
                ),
                _StatItem(
                  label: widget.highLabel,
                  value: widget.formatValue(maxVal),
                  color: c.ink,
                ),
                _StatItem(
                  label: widget.lowLabel,
                  value: widget.formatValue(minVal),
                  color: c.ink,
                ),
                if (pctChange != null)
                  _StatItem(
                    label: widget.changeLabel,
                    value: formatSignedPercent(pctChange),
                    color: trendColor,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: c.muted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: color,
            fontFamily: AppTheme.monoFontFamily,
            fontFamilyFallback: AppTheme.monoFontFamilyFallback,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _HistoryLinePainter extends CustomPainter {
  const _HistoryLinePainter({
    required this.points,
    required this.lineColor,
    required this.gridColor,
    required this.bgColor,
    this.activeIndex,
  });

  final List<MarketHistoryPoint> points;
  final Color lineColor;
  final Color gridColor;
  final Color bgColor;
  final int? activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    const padV = 12.0;
    final usableH = math.max(1.0, size.height - padV * 2);

    var minVal = points.first.value;
    var maxVal = points.first.value;
    for (final p in points) {
      if (p.value < minVal) minVal = p.value;
      if (p.value > maxVal) maxVal = p.value;
    }
    final range = (maxVal - minVal).abs();
    final safeRange = range == 0 ? 1.0 : range;

    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor.withAlpha(140)
      ..strokeWidth = 1.0;
    for (var i = 0; i <= 2; i++) {
      final y = padV + (usableH * i / 2.0);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final norm = range == 0 ? 0.5 : (points[i].value - minVal) / safeRange;
      final y = padV + usableH * (1.0 - norm);
      coords.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 1; i < coords.length; i++) {
      linePath.lineTo(coords[i].dx, coords[i].dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(coords.last.dx, size.height)
      ..lineTo(coords.first.dx, size.height)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withAlpha(56),
          lineColor.withAlpha(4),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(areaPath, areaPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    if (activeIndex != null &&
        activeIndex! >= 0 &&
        activeIndex! < coords.length) {
      final active = coords[activeIndex!];
      final guidePaint = Paint()
        ..color = lineColor.withAlpha(110)
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(active.dx, 0),
        Offset(active.dx, size.height),
        guidePaint,
      );
      canvas.drawCircle(
        active,
        5.5,
        Paint()..color = bgColor,
      );
      canvas.drawCircle(
        active,
        4.0,
        Paint()..color = lineColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HistoryLinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.activeIndex != activeIndex ||
      oldDelegate.gridColor != gridColor;
}
