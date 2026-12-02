import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/theme.dart';

/// Shared loading, error, and shimmer skeleton placeholders matching React `StatusViews`.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.height = 140});

  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: height,
      child: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: p.accent),
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 32, color: p.muted),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.ink),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: Icon(Icons.refresh_rounded, size: 16, color: p.badge),
            label: Text(
              'retry'.tr,
              style: TextStyle(color: p.badge, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class ShimmerResultList extends StatelessWidget {
  const ShimmerResultList({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, __) => Divider(height: 1, color: p.line),
        itemBuilder: (context, _) {
          return LayoutBuilder(
            builder: (_, c) {
              final compact = c.maxWidth < 560;
              final thumb = Container(
                width: compact ? double.infinity : 156,
                height: compact ? 168 : 94,
                decoration: BoxDecoration(
                  color: p.field,
                  borderRadius: BorderRadius.circular(12),
                ),
              );
              final lines = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bar(p, double.infinity, 15),
                  const SizedBox(height: 8),
                  _bar(p, 210, 15),
                  const SizedBox(height: 10),
                  _bar(p, double.infinity, 12),
                  const SizedBox(height: 6),
                  _bar(p, 160, 12),
                  const SizedBox(height: 12),
                  _bar(p, 100, 10),
                ],
              );

              return Padding(
                padding: const EdgeInsets.all(14),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [thumb, const SizedBox(height: 12), lines],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [thumb, const SizedBox(width: 14), Expanded(child: lines)],
                      ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _bar(AppPalette p, double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: p.field,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}
